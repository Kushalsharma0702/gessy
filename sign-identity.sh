#!/bin/bash
# Creates (once) a local self-signed code-signing identity "Gessy Local Signing" in the login keychain.
# Why: an ad-hoc signature changes on every rebuild, so macOS forgets the Accessibility permission.
# Signing with a fixed identity keeps the app's identity — and your permission — stable across rebuilds and restarts.
set -e
NAME="Gessy Local Signing"
KC="$HOME/Library/Keychains/login.keychain-db"
[ -f "$KC" ] || KC="$HOME/Library/Keychains/login.keychain"

if security find-identity 2>/dev/null | grep -q "\"$NAME\""; then exit 0; fi

T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
cat > "$T/o.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CNF
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -keyout "$T/k.pem" -out "$T/c.pem" -config "$T/o.cnf" >/dev/null 2>&1
/usr/bin/openssl pkcs12 -export -inkey "$T/k.pem" -in "$T/c.pem" -name "$NAME" -out "$T/id.p12" -passout pass:gessy >/dev/null 2>&1
security import "$T/id.p12" -k "$KC" -P gessy -T /usr/bin/codesign >/dev/null
# Mark it trusted for code signing (macOS may ask for your password once). Not fatal if skipped.
[ -n "$GESSY_SKIP_TRUST" ] || security add-trusted-cert -r trustRoot -p codeSign -k "$KC" "$T/c.pem" >/dev/null 2>&1 || true
echo "Created local signing identity '$NAME'"
