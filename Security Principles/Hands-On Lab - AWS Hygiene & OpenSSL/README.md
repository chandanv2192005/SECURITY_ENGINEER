# Hands-On Lab — AWS Account Hygiene & OpenSSL Fundamentals

A practical, beginner-friendly lab translating **Security Principles** into real controls across **AWS** and **OpenSSL 3.x**.

> **Privacy Note:** This lab contains **no real AWS account IDs, emails, IP addresses, passwords, MFA secrets, or access keys**. Always keep credentials and `.key` files out of Git repositories.

---

## What You Will Practice

| Lab Action | Security Principle | What Attack / Mistake It Prevents |
| :--- | :--- | :--- |
| AWS Builder ID MFA + Centralized Root Access | **Separation of Privilege** & **Defense in Depth** | Account takeover from a stolen password or leaked root key |
| Daily `ReadOnlyAccess` IAM User | **Principle of Least Privilege** | Accidental deletion or unexpected paid resource creation |
| Zero-Spend Budget Alert (`$1.00` threshold) | **Detective Control / Monitoring** | Silent billing spikes or unauthorized crypto mining |
| SHA-256 Hashing (Tamper Check) | **Integrity** (CIA Triad) | Undetected modification of logs or downloaded files |
| AES-256-CBC + PBKDF2 Encryption | **Confidentiality** (CIA Triad) | Unauthorized reading of sensitive files or traffic |
| X.509 / TLS Certificate Inspection | **Authenticity & Hybrid Trust** | Connecting to fake/impostor servers (MitM attacks) |

---

## Quick Demo (Run Automated OpenSSL Lab)

**Prerequisites:** `openssl` (tested on **OpenSSL 3.6.4**), `bash`, `diff`.

```bash
cd "Security Principles/Hands-On Lab - AWS Hygiene & OpenSSL"
chmod +x demo.sh
./demo.sh
```

The script runs inside a temporary directory created with `mktemp -d` and automatically deletes it when finished.

---

## Part 1 — AWS Account Hygiene (`ap-south-1` Mumbai)

Completed on an **AWS Free Plan** project account.

### Step 1: Lock Down Root Access & Enable MFA
- **Why:** The root login controls the entire AWS account.
- **Procedure:**
  1. In **IAM → Root access management**, verify whether standing root credentials exist. On newer AWS Free Plan / Projects accounts, AWS uses **centralized root access management** (only short-lived privileged sessions for curated recovery actions like deleting a misconfigured S3 bucket or SQS queue policy).
  2. Open **AWS Builder ID → Security** (top-right account menu).
  3. Under **Multi-factor authentication (MFA) devices**, click **Register device** and add an **Authenticator app** or **Passkey / built-in authenticator**.
  4. Verify **2-Step Verification** is also enabled on the federated sign-in provider (e.g., Google/GitHub) and add a **recovery email**.
- **Result:** No standing root credentials on the project account + MFA enabled on the controlling login.

### Step 2: Create a Daily Least-Privilege IAM User
- **Why:** Avoid using full-admin permissions for everyday browsing and labs.
- **Procedure:**
  1. In **IAM → IAM users**, click **Create user**.
  2. Name the user (e.g., `daily-lab-readonly`) and enable **AWS Management Console** access with a strong, unique password stored in a password manager.
  3. Under **Set permissions**, select **Attach policies directly** → attach **`ReadOnlyAccess`**.
  4. Review and click **Create user**. Bookmark the Console sign-in URL locally (do not commit it to Git).
  5. *(Recommended)* Assign an MFA device to this IAM user under its **Security credentials** tab.
- **Result:** Safe daily read-only access for exploring IAM, S3, VPC, and CloudTrail.

### Step 3: Verify / Configure a Zero-Spend Budget Alert
- **Why:** Acts as a **detective control** for both accidental spend and compromised-account abuse.
- **Procedure:**
  1. Search **Budgets** in the AWS Console → open **AWS Budgets**.
  2. Confirm or create a **Zero-Spend Budget** (e.g., `$1.00` threshold) or a `$5.00` monthly cost budget with email notifications.
  3. Confirm status shows **`OK`** (`$0.00` used / `0.00%`).
- **Result:** Early email warning if unexpected usage occurs.

---

## Part 2 — OpenSSL 3.x Hands-On Lab

All offline commands below were verified on **OpenSSL 3.6.4**.

### Step 1: SHA-256 Hashing & Tamper Detection (Integrity)
A hash is a **one-way**, fixed-length fingerprint. Changing even one word completely changes the output (**avalanche effect**).

```bash
mkdir -p /tmp/day1-lab && cd /tmp/day1-lab
echo "hello cloud security" > message.txt
openssl dgst -sha256 message.txt

cp message.txt message_original.txt
echo "tampered" >> message.txt
openssl dgst -sha256 message.txt
```

**Sample Verified Output:**
```text
SHA2-256(message.txt)= 930324f1d372c0d311a43f2af6719684a93a01f349429e909057e158912da6df
SHA2-256(message.txt)= 6c5c9a9ba367969aa6f77d767abe31236c3a2a7f70c5c1ee6bfbb6be3b44c886
```

*Real-world tie-in:* **AWS CloudTrail Log File Validation** uses SHA-256 digests so tampering with audit logs is immediately detectable.

---

### Step 2: Symmetric Encryption & Decryption (Confidentiality)
Unlike hashing (one-way), encryption is **two-way** and requires a secret key.

```bash
cp message_original.txt message.txt

# Encrypt (prompts interactively so the password stays out of shell history)
openssl enc -aes-256-cbc -salt -pbkdf2 -iter 100000 -in message.txt -out message.enc

# Peek at encrypted bytes
head -c 80 message.enc; echo

# Decrypt back and verify exact match
openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 -in message.enc -out message.dec
diff -u message.txt message.dec && echo "EXACT_MATCH"
```

**Key Flags:**
- `-aes-256-cbc` — 256-bit AES symmetric cipher (same key encrypts and decrypts).
- `-salt` — mixes random data so encrypting identical files produces different ciphertexts.
- `-pbkdf2 -iter 100000` — slows down key derivation to resist offline brute-force guessing.

> **Production note:** `openssl enc` uses CBC mode for CLI convenience. Real production apps and TLS 1.3 prefer **AEAD** ciphers (`AES-256-GCM` or `ChaCha20-Poly1305`), which provide both confidentiality and tamper detection.

---

### Step 3: X.509 / TLS Certificate Inspection (Trust & Hybrid TLS)
Certificates act like a digital passport proving a server's identity before your browser establishes a fast symmetric session key.

**Offline self-signed demo:**
```bash
openssl req -x509 -newkey rsa:2048 -nodes \
  -keyout lab.key -out lab.crt -days 7 -subj "/CN=day1-lab.local" 2>/dev/null

openssl x509 -in lab.crt -noout -subject -issuer -dates -fingerprint -sha256
```

**Live TLS certificate check (requires internet access):**
```bash
openssl s_client -connect google.com:443 -servername google.com </dev/null 2>/dev/null \
  | openssl x509 -noout -subject -issuer -dates -ext subjectAltName
```

**What to inspect:**
- `subject` vs. `issuer` — matching values mean **self-signed**; a trusted website is signed by a **Certificate Authority (CA)**.
- `notBefore` / `notAfter` — certificate validity window.
- `subjectAltName` (SAN) — exact hostnames covered by the certificate.

---

### Cleanup

```bash
cd ~ && rm -rf /tmp/day1-lab
```
