#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# scripts/audit-rede.sh (#62, RNF06): destinos esperados e novos numa captura pcap. Sem rede e sem root: a
# captura de teste e gerada aqui com python3 (Ethernet, IPv4, DNS, TCP SYN e TLS ClientHello).

bats_require_minimum_version 1.5.0

AUD="$BATS_TEST_DIRNAME/../../scripts/audit-rede.sh"
CONF_REAL="$BATS_TEST_DIRNAME/../../iso/config/rede-destinos.conf"

setup() {
  CONF="$BATS_TEST_TMPDIR/destinos.conf"
  cat > "$CONF" << 'EOF'
# teste
archive.ubuntu.com | apt | espelho
*.mozilla.org | firefox | servicos do navegador
*.arpa | resolvedor | reversas
EOF
  PCAP="$BATS_TEST_TMPDIR/rede.pcap"
}

# mkpcap <eventos...>: dns:nome:ip (consulta e resposta; ip "-" sem resposta), syn:ip:porta, sni:ip:nome (SYN e
# ClientHello), v6syn:ip_v6:porta (SYN IPv6 e um mDNS IPv6 que deve ser ignorado), v6ext:ip_v6:porta (SYN IPv6 depois de um
# cabecalho de extensao), udp:ip:porta, dnspub:ip (consulta DNS direto a um resolvedor publico), dnstcp:nome (consulta DNS sobre
# TCP), frag:ip (fragmento IPv4 que nao e o primeiro, deve ser ignorado), dhcp e mdns (devem ser ignorados), vazia (sem pacote).
mkpcap() {
  python3 - "$PCAP" "$@" << 'PY'
import ipaddress, struct, sys

out, eventos = sys.argv[1], sys.argv[2:]
GUEST, RES = "10.0.2.15", "10.0.2.3"


def ip4(s):
    return bytes(int(x) for x in s.split("."))


def eth(p):
    tipo = b"\x86\xdd" if p[0] >> 4 == 6 else b"\x08\x00"
    return b"\x52\x54\x00\x12\x34\x56\x52\x55\x0a\x00\x02\x02" + tipo + p


def ipv6(src, dst, nxt, l4):
    return (struct.pack(">IHBB", 0x60000000, len(l4), nxt, 64) + ipaddress.ip_address(src).packed
            + ipaddress.ip_address(dst).packed + l4)


def ipv4(src, dst, proto, l4, frag=0):
    return struct.pack(">BBHHHBBH", 0x45, 0, 20 + len(l4), 0, frag, 64, proto, 0) + ip4(src) + ip4(dst) + l4


def udp(sp, dp, p):
    return struct.pack(">HHHH", sp, dp, 8 + len(p), 0) + p


def tcp(sp, dp, flags, p=b""):
    return struct.pack(">HHIIBBHHH", sp, dp, 0, 0, 0x50, flags, 1000, 0, 0) + p


def qname(n):
    return b"".join(bytes([len(x)]) + x.encode() for x in n.split(".")) + b"\0"


def dnsq(n):
    return struct.pack(">HHHHHH", 1, 0x0100, 1, 0, 0, 0) + qname(n) + struct.pack(">HH", 1, 1)


def dnsr(n, ip):
    return (struct.pack(">HHHHHH", 1, 0x8180, 1, 1, 0, 0) + qname(n) + struct.pack(">HH", 1, 1)
            + b"\xc0\x0c" + struct.pack(">HHIH", 1, 1, 60, 4) + ip4(ip))


def hello(sni):
    nm = sni.encode()
    sn = struct.pack(">BH", 0, len(nm)) + nm
    sl = struct.pack(">H", len(sn)) + sn
    ext = struct.pack(">HH", 0, len(sl)) + sl
    corpo = (b"\x03\x03" + b"\0" * 32 + b"\0" + struct.pack(">H", 2) + b"\x13\x01" + b"\x01\x00"
             + struct.pack(">H", len(ext)) + ext)
    hs = b"\x01" + struct.pack(">I", len(corpo))[1:] + corpo
    return b"\x16\x03\x01" + struct.pack(">H", len(hs)) + hs


pk = []
for ev in eventos:
    t, *a = ev.split(":")
    if t == "dns":
        pk.append(ipv4(GUEST, RES, 17, udp(40000, 53, dnsq(a[0]))))
        if a[1] != "-":
            pk.append(ipv4(RES, GUEST, 17, udp(53, 40000, dnsr(a[0], a[1]))))
    elif t == "syn":
        pk.append(ipv4(GUEST, a[0], 6, tcp(40001, int(a[1]), 0x02)))
    elif t == "v6syn":  # endereco IPv6 com _ no lugar de :
        pk.append(ipv6("fec0::15", a[0].replace("_", ":"), 6, tcp(40004, int(a[1]), 0x02)))
        pk.append(ipv6("fe80::1", "ff02::fb", 17, udp(5353, 5353, b"x" * 8)))
    elif t == "v6ext":  # cabecalho de opcoes de destino (60) antes do TCP
        pk.append(ipv6("fec0::15", a[0].replace("_", ":"), 60, bytes([6, 0, 1, 4, 0, 0, 0, 0])
                       + tcp(40005, int(a[1]), 0x02)))
    elif t == "dnspub":
        pk.append(ipv4(GUEST, a[0], 17, udp(40006, 53, dnsq("exemplo.mozilla.org"))))
    elif t == "dnstcp":
        q = dnsq(a[0])
        pk.append(ipv4(GUEST, RES, 6, tcp(40007, 53, 0x18, struct.pack(">H", len(q)) + q)))
    elif t == "frag":
        pk.append(ipv4(GUEST, a[0], 17, udp(40008, 9999, b"x" * 8), frag=185))
    elif t == "sni":
        pk.append(ipv4(GUEST, a[0], 6, tcp(40002, 443, 0x02)))
        pk.append(ipv4(GUEST, a[0], 6, tcp(40002, 443, 0x18, hello(a[1]))))
    elif t == "udp":
        pk.append(ipv4(GUEST, a[0], 17, udp(40003, int(a[1]), b"x" * 8)))
    elif t == "dhcp":
        pk.append(ipv4("0.0.0.0", "255.255.255.255", 17, udp(68, 67, b"x" * 8)))
    elif t == "mdns":
        pk.append(ipv4(GUEST, "224.0.0.251", 17, udp(5353, 5353, b"x" * 8)))
if "vazia" in eventos:
    pk = []
with open(out, "wb") as f:
    f.write(struct.pack("<IHHiIII", 0xA1B2C3D4, 2, 4, 0, 0, 65535, 1))
    for p in pk:
        q = eth(p)
        f.write(struct.pack("<IIII", 0, 0, len(q), len(q)) + q)
PY
}

@test "T-REDE-01: so destinos esperados: sai 0 e a tabela mostra o motivo" {
  mkpcap dhcp mdns dns:archive.ubuntu.com:91.189.91.82 syn:91.189.91.82:80 \
    dns:ftp.mozilla.org:34.1.2.3 sni:34.1.2.3:ftp.mozilla.org dns:3.2.0.10.in-addr.arpa:-
  run "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 0 ]
  [[ "$output" == *'| `archive.ubuntu.com` | dns, tcp/80 | esperado | apt | espelho |'* ]]
  [[ "$output" == *'| `ftp.mozilla.org` | dns, tcp/443 | esperado | firefox |'* ]]
  [[ "$output" == *'| `3.2.0.10.in-addr.arpa` | dns | esperado |'* ]]
  [[ "$output" == *"Todos os destinos estao"* ]]
}

@test "T-REDE-02: DHCP, mDNS e o resolvedor do QEMU nao contam como destino" {
  mkpcap dhcp mdns
  run "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Destinos distintos: 0"* ]]
}

@test "T-REDE-03: nome consultado fora da lista e novo: sai 10 e o nome vai ao stderr" {
  mkpcap dns:telemetria.exemplo.com:-
  run --separate-stderr "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 10 ]
  [[ "$output" == *'| `telemetria.exemplo.com` | dns | **NOVO** |'* ]]
  [[ "$stderr" == *"novo: telemetria.exemplo.com"* ]]
}

@test "T-REDE-04: conexao nomeada pelo SNI casa com a regra, sem nome vira ip:porta e e novo" {
  mkpcap sni:34.1.2.3:ftp.mozilla.org syn:52.9.9.9:8443
  run --separate-stderr "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 10 ]
  [[ "$output" == *'| `ftp.mozilla.org` | tcp/443 | esperado |'* ]]
  [[ "$stderr" == *"novo: 52.9.9.9:8443"* ]]
  [[ "$stderr" != *"mozilla"* ]]
}

@test "T-REDE-05: UDP a endereco publico (QUIC) e nomeado pela resposta do DNS" {
  mkpcap dns:cdn.mozilla.org:34.9.9.9 udp:34.9.9.9:443
  run "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 0 ]
  [[ "$output" == *'| `cdn.mozilla.org` | dns, udp/443 | esperado |'* ]]
}

@test "T-REDE-06: padrao com * nao cobre o dominio raiz" {
  mkpcap dns:mozilla.org:-
  run "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 10 ]
}

@test "T-REDE-07: nome vindo da rede e higienizado na saida" {
  mkpcap 'dns:a`b$(x).exemplo.com:-'
  run --separate-stderr "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 10 ]
  [[ "$output" != *'`b'* ]]
  [[ "$output" != *'$('* ]]
  [[ "$stderr" == *"novo: a?b??x?.exemplo.com"* ]]
}

@test "T-REDE-08: captura ausente, vazia ou invalida sai 2" {
  run "$AUD" "$BATS_TEST_TMPDIR/nao-existe.pcap" "$CONF"
  [ "$status" -eq 2 ]
  : > "$PCAP"
  run "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 2 ]
  printf 'isto nao e uma captura de rede pcap' > "$PCAP"
  run "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 2 ]
}

@test "T-REDE-09: linha invalida na lista de destinos sai 2" {
  printf 'so-dois-campos | apt\n' > "$CONF"
  mkpcap dhcp
  run "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 2 ]
}

@test "T-REDE-10: a lista real e valida e cobre espelho, Mozilla, Flathub e a checagem do NetworkManager" {
  mkpcap dns:br.archive.ubuntu.com:-  dns:security.ubuntu.com:- dns:packages.mozilla.org:- \
    dns:firefox.settings.services.mozilla.com:- dns:detectportal.firefox.com:- dns:dl.flathub.org:- \
    dns:connectivity-check.ubuntu.com:- dns:cdn.fwupd.org:-
  run "$AUD" "$PCAP" "$CONF_REAL"
  [ "$status" -eq 0 ]
}

@test "T-REDE-11: a lista real nao aceita destino de telemetria conhecido" {
  mkpcap dns:daisy.ubuntu.com:- dns:popcon.ubuntu.com:- dns:metrics.ubuntu.com:- dns:motd.ubuntu.com:- \
    dns:crash-reports.exemplo:- dns:telemetry.kde.org:-
  run --separate-stderr "$AUD" "$PCAP" "$CONF_REAL"
  [ "$status" -eq 10 ]
  [[ "$stderr" == *"novo: daisy.ubuntu.com"* ]]
  [[ "$stderr" == *"novo: popcon.ubuntu.com"* ]]
  [[ "$stderr" == *"novo: motd.ubuntu.com"* ]]
}

@test "T-REDE-12: conexao IPv6 sem nome e novo (e o multicast IPv6 nao conta)" {
  mkpcap v6syn:2606_4700__1111:443
  run --separate-stderr "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 10 ]
  [[ "$stderr" == *"novo: 2606:4700::1111:443"* ]]
  [[ "$output" == *"Destinos distintos: 1"* ]]
}

@test "T-REDE-13: varios nomes (SNI) no mesmo IP aparecem todos, nao so o ultimo" {
  mkpcap sni:34.1.2.3:ftp.mozilla.org sni:34.1.2.3:telemetria.exemplo.com
  run --separate-stderr "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 10 ]
  [[ "$output" == *'| `ftp.mozilla.org` | tcp/443 | esperado |'* ]]
  [[ "$output" == *'| `telemetria.exemplo.com` | tcp/443 | **NOVO** |'* ]]
}

@test "T-REDE-14: consulta DNS direto a resolvedor publico conta como contato com o resolvedor" {
  mkpcap dnspub:8.8.8.8
  run --separate-stderr "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 10 ]
  [[ "$stderr" == *"novo: 8.8.8.8:53"* ]]
}

@test "T-REDE-15: captura sem nenhum pacote e erro (filter-dump quebrado), nao aprovacao" {
  mkpcap vazia
  run "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 2 ]
}

@test "T-REDE-16: IPv6 com cabecalho de extensao e DNS sobre TCP sao lidos; fragmento IPv4 nao vira destino" {
  mkpcap v6ext:2606_4700__1111:443 dnstcp:telemetria.exemplo.com frag:52.9.9.9
  run --separate-stderr "$AUD" "$PCAP" "$CONF"
  [ "$status" -eq 10 ]
  [[ "$stderr" == *"novo: 2606:4700::1111:443"* ]]
  [[ "$stderr" == *"novo: telemetria.exemplo.com"* ]]
  [[ "$stderr" != *"52.9.9.9"* ]]
  [[ "$output" == *"Destinos distintos: 2"* ]]
}

@test "T-REDE-17: a checagem de conectividade esta na lista com o motivo (portal cativo, decisao do dono), sem pendencia" {
  linha="$(grep -E '^connectivity-check\.ubuntu\.com \|' "$CONF_REAL")"
  [[ "$linha" == *"NetworkManager"* ]]
  [[ "$linha" == *"portal cativo"* ]]
  [[ "$linha" == *"decisao do dono"* ]]
  [[ "$linha" != *"em aberto"* ]]
}

@test "T-REDE-18: a geolocalizacao do Firefox (beacondb) e o changelogs.ubuntu.com seguem como NOVO na lista real" {
  mkpcap dns:api.beacondb.net:- dns:changelogs.ubuntu.com:-
  run --separate-stderr "$AUD" "$PCAP" "$CONF_REAL"
  [ "$status" -eq 10 ]
  [[ "$stderr" == *"novo: api.beacondb.net"* ]]
  [[ "$stderr" == *"novo: changelogs.ubuntu.com"* ]]
}