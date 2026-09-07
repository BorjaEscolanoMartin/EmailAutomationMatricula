#!/usr/bin/env bash
#
# Genera certificados TLS autofirmados (CA local + leaf) para los dos
# dominios de correo del laboratorio: alumnos.es / mail.alumnos.es e
# iessequeros.com / mail.iessequeros.com.
#
# Sustituye a las claves privadas que antes se versionaban por error en
# infraestructura/config_*/ssl/. No forman parte del arranque por defecto
# del stack (compose.yml no define SSL_TYPE, ver README), pero se dejan
# listas para cuando se quiera activar TLS en docker-mailserver.
#
# Requiere: openssl.
#
# Uso:
#   scripts/gen-certs.sh
#
# Escribe (relativo a la raíz del repo), por dominio:
#   infraestructura/config_<dominio>/ssl/demoCA/{cacert,cakey}.pem
#   infraestructura/config_<dominio>/ssl/mail.<dominio>-{cert,key}.pem

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DAYS="${DAYS:-3650}"

gen_domain_certs() {
  local domain="$1" host="$2" out_dir="$3"

  mkdir -p "$out_dir/demoCA"

  echo "==> Generando CA local para ${domain} en ${out_dir}/demoCA/"
  openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout "$out_dir/demoCA/cakey.pem" \
    -out "$out_dir/demoCA/cacert.pem" \
    -days "$DAYS" \
    -subj "/CN=${domain} lab root CA" \
    -addext "subjectAltName=DNS:${domain},DNS:${host}" \
    -addext "basicConstraints=critical,CA:true" \
    >/dev/null 2>&1

  echo "==> Generando clave + CSR para ${host}"
  openssl req -newkey rsa:2048 -nodes \
    -keyout "$out_dir/${host}-key.pem" \
    -out "$out_dir/${host}.csr" \
    -subj "/CN=${host}" \
    -addext "subjectAltName=DNS:${domain},DNS:${host}" \
    >/dev/null 2>&1

  echo "==> Firmando el leaf de ${host} con la CA local"
  openssl x509 -req \
    -in "$out_dir/${host}.csr" \
    -CA "$out_dir/demoCA/cacert.pem" -CAkey "$out_dir/demoCA/cakey.pem" -CAcreateserial \
    -out "$out_dir/${host}-cert.pem" \
    -days "$DAYS" \
    -extfile <(printf "subjectAltName=DNS:%s,DNS:%s" "$domain" "$host") \
    >/dev/null 2>&1

  rm -f "$out_dir/${host}.csr" "$out_dir/demoCA/cacert.srl"

  echo "OK: ${out_dir}/${host}-cert.pem + ${host}-key.pem (CA: ${out_dir}/demoCA/)"
}

gen_domain_certs "alumnos.es" "mail.alumnos.es" \
  "$ROOT_DIR/infraestructura/config_alumnos/ssl"

gen_domain_certs "iessequeros.com" "mail.iessequeros.com" \
  "$ROOT_DIR/infraestructura/config_iessequeros/ssl"

echo
echo "Certificados regenerados. Para activarlos en docker-mailserver añade"
echo "SSL_TYPE=self-signed y monta el ./ssl correspondiente (ver README)."
