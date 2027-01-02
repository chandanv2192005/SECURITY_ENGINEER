#!/usr/bin/env bash
set -euo pipefail

# Reproducible, zero-secret OpenSSL demo for Security Principles Hands-On Lab.
# Uses a temporary directory and deletes all generated files automatically on exit.

LAB_DIR="$(mktemp -d "${TMPDIR:-/tmp}/security-principles-lab.XXXXXX")"
trap 'rm -rf "$LAB_DIR"' EXIT

DEMO_PASS="DemoOnly-NotASecret-2027!"

echo "=== Security Principles: OpenSSL Hands-On Demo ==="
openssl version
echo "Working directory: $LAB_DIR (auto-cleaned on exit)"
echo

echo "--- 1. Integrity: SHA-256 Hashing & Tamper Detection ---"
printf 'hello cloud security\n' > "$LAB_DIR/message.txt"
cp "$LAB_DIR/message.txt" "$LAB_DIR/message_original.txt"
echo "Original hash:"
openssl dgst -sha256 "$LAB_DIR/message.txt"

printf 'tampered\n' >> "$LAB_DIR/message.txt"
echo "Tampered hash (avalanche effect):"
openssl dgst -sha256 "$LAB_DIR/message.txt"
echo

echo "--- 2. Confidentiality: AES-256-CBC Encrypt & Decrypt (PBKDF2) ---"
cp "$LAB_DIR/message_original.txt" "$LAB_DIR/message.txt"
# Non-interactive passphrase is used strictly for this automated demo.
# For real files, omit -pass so OpenSSL prompts interactively.
openssl enc -aes-256-cbc -salt -pbkdf2 -iter 100000 \
  -in "$LAB_DIR/message.txt" -out "$LAB_DIR/message.enc" \
  -pass "pass:${DEMO_PASS}"

echo "Encrypted file size: $(wc -c < "$LAB_DIR/message.enc" | tr -d ' ') bytes (binary ciphertext)"

openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 \
  -in "$LAB_DIR/message.enc" -out "$LAB_DIR/message.dec" \
  -pass "pass:${DEMO_PASS}"

diff -u "$LAB_DIR/message.txt" "$LAB_DIR/message.dec"
echo "Decrypt verification: EXACT_MATCH"
echo

echo "--- 3. Trust: Self-Signed X.509 Certificate Inspection ---"
openssl req -x509 -newkey rsa:2048 -nodes \
  -keyout "$LAB_DIR/lab.key" -out "$LAB_DIR/lab.crt" \
  -days 7 -subj "/CN=day1-lab.local" 2>/dev/null

openssl x509 -in "$LAB_DIR/lab.crt" -noout -subject -issuer -dates -fingerprint -sha256
echo

echo "Tip: To inspect a live CA-signed TLS certificate, run:"
echo "  openssl s_client -connect google.com:443 -servername google.com </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -dates -ext subjectAltName"
echo
echo "=== Demo Complete (temp directory cleaned) ==="
