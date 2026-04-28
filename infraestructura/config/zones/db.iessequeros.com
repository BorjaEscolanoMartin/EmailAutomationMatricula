$TTL 86400
@   IN  SOA ns1.iessequeros.com. admin.iessequeros.com. (
        2025020801  ; Serial
        3600        ; Refresh
        1800        ; Retry
        604800      ; Expire
        86400 )     ; Minimum TTL

    IN  NS  ns1.iessequeros.com.

ns1 IN  A   10.0.2.22

@   IN  A   10.0.2.22
www IN A    10.0.2.22
; ---- CORREO ----
@       IN MX 20 mail.iessequeros.com.
mail    IN A  10.0.2.22

@       IN TXT "v=spf1 ip4:10.0.2.22 include:_spf.google.com ~all"