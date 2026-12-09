#!/bin/bash
set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR" || exit 1

# Use exported variables from install-step-one.sh, or fall back to defaults if run standalone
DOMAIN_NAME="${DOMAIN_NAME:-yourdomain.local}"
SERVER_IP="${SERVER_IP:-$(hostname -I | awk '{print $1}')}"
SUBJ_C="${SUBJ_C:-US}"
SUBJ_ST="${SUBJ_ST:-Your State/Province}"
SUBJ_O="${SUBJ_O:-Your Organization Name}"
CLIENT_NAME="${CLIENT_NAME:-client-01}"
CLIENT_P12_PASS="${CLIENT_P12_PASS:-ChangeMe123!}"

CERT_DIR="./certs"
sudo rm -rf "$CERT_DIR"
mkdir -p "$CERT_DIR"

echo "1. Generating Root CA..."
openssl genrsa -out "$CERT_DIR/rootCA.key" 4096
openssl req -x509 -new -nodes -key "$CERT_DIR/rootCA.key" -sha256 -days 3650 \
  -subj "/C=$SUBJ_C/ST=$SUBJ_ST/O=$SUBJ_O/CN=${SUBJ_O} Internal Root CA" \
  -addext "basicConstraints=critical,CA:TRUE" \
  -addext "keyUsage=critical,keyCertSign,cRLSign" \
  -out "$CERT_DIR/rootCA.crt"

echo "2. Generating Server Key and CSR..."
openssl genrsa -out "$CERT_DIR/server.key" 2048
openssl req -new -key "$CERT_DIR/server.key" \
  -subj "/C=$SUBJ_C/ST=$SUBJ_ST/O=$SUBJ_O/CN=proxy.$DOMAIN_NAME" \
  -out "$CERT_DIR/server.csr"

echo "3. Creating Server SAN configuration..."
cat > "$CERT_DIR/server_san.ext" << EOF
authorityKeyIdentifier=keyid,issuer
basicConstraints=CA:FALSE
keyUsage = digitalSignature, nonRepudiation, keyEncipherment, dataEncipherment
extendedKeyUsage = serverAuth
subjectAltName = @alt_names

[alt_names]
DNS.1 = $DOMAIN_NAME
DNS.2 = *.$DOMAIN_NAME
IP.1 = 172.17.0.1
IP.2 = $SERVER_IP
EOF

echo "4. Signing Server Certificate..."
openssl x509 -req -in "$CERT_DIR/server.csr" -CA "$CERT_DIR/rootCA.crt" \
  -CAkey "$CERT_DIR/rootCA.key" -CAcreateserial -out "$CERT_DIR/server.crt" \
  -days 825 -sha256 -extfile "$CERT_DIR/server_san.ext"

echo "5. Generating Client Key and CSR..."
openssl genrsa -out "$CERT_DIR/$CLIENT_NAME.key" 2048
openssl req -new -key "$CERT_DIR/$CLIENT_NAME.key" \
  -subj "/C=$SUBJ_C/ST=$SUBJ_ST/O=$SUBJ_O/CN=$CLIENT_NAME" \
  -out "$CERT_DIR/$CLIENT_NAME.csr"

echo "6. Signing Client Certificate and creating .p12 bundle..."
cat > "$CERT_DIR/client_ext.ext" << EOF
authorityKeyIdentifier=keyid,issuer
basicConstraints=CA:FALSE
keyUsage = digitalSignature, keyEncipherment
extendedKeyUsage = clientAuth
EOF

openssl x509 -req -in "$CERT_DIR/$CLIENT_NAME.csr" -CA "$CERT_DIR/rootCA.crt" \
  -CAkey "$CERT_DIR/rootCA.key" -CAcreateserial -out "$CERT_DIR/$CLIENT_NAME.crt" \
  -days 825 -sha256 -extfile "$CERT_DIR/client_ext.ext"

openssl pkcs12 -export -out "$CERT_DIR/$CLIENT_NAME.p12" \
  -inkey "$CERT_DIR/$CLIENT_NAME.key" -in "$CERT_DIR/$CLIENT_NAME.crt" \
  -certfile "$CERT_DIR/rootCA.crt" -passout pass:"$CLIENT_P12_PASS"

echo "7. Creating Squid CA PEM bundle and setting permissions..."
cat "$CERT_DIR/rootCA.crt" "$CERT_DIR/rootCA.key" > "$CERT_DIR/squidCA.pem"

echo "8. Publishing public Root CA certificate to HTTPD web root..."
mkdir -p ./squidguarderrors
sudo cp "$CERT_DIR/rootCA.crt" ./squidguarderrors/rootCA.crt
sudo chmod 644 ./squidguarderrors/rootCA.crt

# Clean up temporary files
rm "$CERT_DIR"/*.csr "$CERT_DIR"/*.ext

# Set ownership for Squid container user (UID 13 / proxy)
sudo chown -R 13:13 "$CERT_DIR"
sudo chmod 750 "$CERT_DIR"
sudo chmod 640 "$CERT_DIR/squidCA.pem" "$CERT_DIR/rootCA.key"

echo "Done! Certificates are located in $CERT_DIR/"
