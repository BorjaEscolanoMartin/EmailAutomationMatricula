$TTL 86400
@   IN  SOA ns1.alumnos.es. admin.alumnos.es. (
        2025020801
        3600
        1800
        604800
        86400 )

    IN  NS  ns1.alumnos.es.

ns1 IN  A   10.0.2.21

@   IN  A   10.0.2.21
www IN A    10.0.2.21
; ---- CORREO ----
@       IN MX 10 mail.alumnos.es.
mail    IN A  10.0.2.21


@       IN TXT "v=spf1 ip4:10.0.2.21 include:_spf.google.com ~all"