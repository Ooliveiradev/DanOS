#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Auditoria de rede do DanOS (F1, #62, RNF06): lista os destinos que o sistema contatou numa captura pcap e
# separa os esperados (iso/config/rede-destinos.conf) dos novos.
# Uso: scripts/audit-rede.sh <captura.pcap> [rede-destinos.conf]
#
# A captura vem do boot-test (QEMU, `-object filter-dump`, so o que a VM mandou e recebeu). Destinos:
#  - nomes consultados no DNS (porta 53);
#  - conexoes de saida (TCP SYN e UDP a enderecos publicos), nomeadas pelo nome do TLS (SNI) ou pela resposta do DNS;
#  - conexao sem nome entra como `ip:porta` e conta como novo.
# Local, multicast, broadcast (DHCP, mDNS) e o resolvedor do QEMU nao contam; consulta DNS a resolvedor publico conta como `ip:53`.
# Saida (stdout): tabela em markdown. Nomes novos tambem vao ao stderr, um por linha `novo: <destino>`.
# Codigos de saida: 0 = todos esperados, 10 = ha destino novo, 2 = erro (arquivo ausente, invalido, vazio ou sem pacote).
# Exige python3 (so a biblioteca padrao).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PCAP="${1:?uso: audit-rede.sh <captura.pcap> [rede-destinos.conf]}"
CONF="${2:-$ROOT/iso/config/rede-destinos.conf}"
[ -r "$PCAP" ] || { echo "audit-rede: nao consigo ler $PCAP" >&2; exit 2; }
[ -r "$CONF" ] || { echo "audit-rede: nao consigo ler $CONF" >&2; exit 2; }

exec python3 - "$PCAP" "$CONF" << 'PY'
import fnmatch
import ipaddress
import re
import struct
import sys

pcap_path, conf_path = sys.argv[1], sys.argv[2]


def erro(msg):
    print("audit-rede: " + msg, file=sys.stderr)
    sys.exit(2)


# Regras esperadas: padrao | componente | motivo
regras = []
with open(conf_path, encoding="utf-8") as f:
    for linha in f:
        linha = linha.strip()
        if not linha or linha.startswith("#"):
            continue
        partes = [p.strip() for p in linha.split("|")]
        if len(partes) != 3 or not partes[0]:
            erro("linha invalida em %s: %s" % (conf_path, linha))
        regras.append((partes[0].lower(), partes[1], partes[2]))

with open(pcap_path, "rb") as f:
    dados = f.read()
if len(dados) < 24:
    erro("captura vazia ou invalida: " + pcap_path)
if dados[:4] == b"\xd4\xc3\xb2\xa1":
    e = "<"
elif dados[:4] == b"\xa1\xb2\xc3\xd4":
    e = ">"
else:
    erro("formato de captura nao reconhecido (esperado pcap classico)")
if struct.unpack(e + "I", dados[20:24])[0] != 1:
    erro("tipo de enlace nao suportado (esperado Ethernet)")


def le_nome(msg, i):
    """Le um nome DNS (com compressao) em msg[i:]; devolve (nome, posicao depois dele)."""
    partes, fim, saltos = [], None, 0
    while True:
        n = msg[i]
        if n == 0:
            i += 1
            break
        if n & 0xC0 == 0xC0:
            if fim is None:
                fim = i + 2
            i = ((n & 0x3F) << 8) | msg[i + 1]
            saltos += 1
            if saltos > 20:
                raise ValueError("compressao em ciclo")
            continue
        partes.append(msg[i + 1:i + 1 + n].decode("ascii", "replace"))
        i += 1 + n
    return ".".join(partes).lower(), (fim if fim is not None else i)


def le_sni(carga):
    """Nome do servidor (SNI) de um TLS ClientHello, ou None."""
    if len(carga) < 6 or carga[0] != 0x16 or carga[5] != 1:
        return None
    i = 43  # registro (5) + cabecalho do handshake (4) + versao (2) + aleatorio (32)
    i += 1 + carga[i]
    i += 2 + struct.unpack(">H", carga[i:i + 2])[0]
    i += 1 + carga[i]
    fim = i + 2 + struct.unpack(">H", carga[i:i + 2])[0]
    i += 2
    while i + 4 <= fim:
        tipo, tam = struct.unpack(">HH", carga[i:i + 4])
        i += 4
        if tipo == 0:
            n = struct.unpack(">H", carga[i + 3:i + 5])[0]
            return carga[i + 5:i + 5 + n].decode("ascii", "replace").lower()
        i += tam
    return None


consultas = set()   # nomes consultados no DNS
nome_do_ip = {}     # ip -> nomes (resposta do DNS)
sni_do_ip = {}      # ip -> nomes (TLS); um IP pode servir varios nomes, todos contam
conexoes = set()    # (ip, proto, porta)
pacotes = 0


def publico(ip):
    a = ipaddress.ip_address(ip)
    # O Python trata multicast IPv4 (224.0.0.0/4) e o site-local do QEMU (fec0::/10) como globais.
    return a.is_global and not a.is_multicast and not getattr(a, "is_site_local", False)


def dns(msg):
    qd, an = struct.unpack(">HH", msg[4:8])
    resposta = bool(msg[2] & 0x80)
    i, nome = 12, ""
    for _ in range(qd):
        nome, i = le_nome(msg, i)
        i += 4
        if not resposta:
            consultas.add(nome)
    if not resposta:
        return
    for _ in range(an):
        _, i = le_nome(msg, i)
        tipo, _, _, tam = struct.unpack(">HHIH", msg[i:i + 10])
        i += 10
        if tipo in (1, 28) and tam == (4 if tipo == 1 else 16):
            nome_do_ip.setdefault(str(ipaddress.ip_address(msg[i:i + tam])), set()).add(nome)
        i += tam


def analisa(pkt):
    if len(pkt) < 34:
        return
    tipo = struct.unpack(">H", pkt[12:14])[0]
    if tipo == 0x0800:
        if struct.unpack(">H", pkt[20:22])[0] & 0x1FFF:
            return  # fragmento que nao e o primeiro: nao tem cabecalho TCP/UDP
        ihl = (pkt[14] & 15) * 4
        proto = pkt[23]
        orig = str(ipaddress.ip_address(pkt[26:30]))
        dest = str(ipaddress.ip_address(pkt[30:34]))
        l4 = pkt[14 + ihl:]
    elif tipo == 0x86DD:
        proto = pkt[20]
        orig = str(ipaddress.ip_address(pkt[22:38]))
        dest = str(ipaddress.ip_address(pkt[38:54]))
        l4 = pkt[54:]
        # Cabecalhos de extensao (opcoes, roteamento, fragmento) antes do TCP/UDP.
        while proto in (0, 43, 44, 60):
            if len(l4) < 8:
                return
            if proto == 44 and struct.unpack(">H", l4[2:4])[0] & 0xFFF8:
                return
            proto, tam = l4[0], (8 if proto == 44 else (l4[1] + 1) * 8)
            l4 = l4[tam:]
    else:
        return
    if proto not in (6, 17) or len(l4) < 8:
        return
    sp, dp = struct.unpack(">HH", l4[:4])
    if proto == 17:
        carga = l4[8:]
        if dp == 53 or sp == 53:
            try:
                dns(carga)
            except (ValueError, IndexError, struct.error):
                pass
        # Consulta direto a um resolvedor publico (fora do resolvedor do QEMU) tambem e contato com esse servidor.
        if publico(dest) and not publico(orig):
            conexoes.add((dest, "udp", dp))
        return
    if len(l4) < 20:
        return
    flags = l4[13]
    carga = l4[(l4[12] >> 4) * 4:]
    if sp == 53 or dp == 53:  # DNS sobre TCP: prefixo de 2 bytes com o tamanho
        try:
            dns(carga[2:])
        except (ValueError, IndexError, struct.error):
            pass
    if not publico(dest) or publico(orig):
        return
    if flags & 0x02 and not flags & 0x10:
        conexoes.add((dest, "tcp", dp))
    elif carga:
        try:
            sni = le_sni(carga)
        except (IndexError, struct.error):
            sni = None
        if sni:
            sni_do_ip.setdefault(dest, set()).add(sni)


pos = 24
while pos + 16 <= len(dados):
    incl = struct.unpack(e + "I", dados[pos + 8:pos + 12])[0]
    pkt = dados[pos + 16:pos + 16 + incl]
    pos += 16 + incl
    pacotes += 1
    try:
        analisa(pkt)
    except (ValueError, IndexError, struct.error):
        continue

# O boot sempre gera trafego (DHCP, DNS): captura sem nenhum pacote e filter-dump quebrado, nao rede quieta.
if pacotes == 0:
    erro("captura sem nenhum pacote: " + pcap_path)

# Destino -> tipos de contato.
destinos = {}
for nome in consultas:
    destinos.setdefault(nome, set()).add("dns")
for ip, proto, porta in conexoes:
    nomes = sni_do_ip.get(ip) or nome_do_ip.get(ip) or {"%s:%d" % (ip, porta)}
    for chave in nomes:
        destinos.setdefault(chave, set()).add("%s/%d" % (proto, porta))


def limpa(txt):
    """Texto vindo da rede e nao confiavel: so caracteres seguros no markdown e nas anotacoes do CI."""
    return re.sub(r"[^A-Za-z0-9._:*\[\]/-]", "?", txt)


def acha(destino):
    for padrao, comp, motivo in regras:
        if fnmatch.fnmatchcase(destino, padrao):
            return comp, motivo
    return None


print("### Auditoria de rede do boot (captura do QEMU)")
print()
print("Pacotes capturados: %d. Destinos distintos: %d." % (pacotes, len(destinos)))
print()
novos = []
if destinos:
    print("| Destino | Contato | Situacao | Componente | Motivo |")
    print("|---|---|---|---|---|")
for destino in sorted(destinos):
    achou = acha(destino)
    limpo = limpa(destino)
    contato = ", ".join(sorted(destinos[destino]))
    if achou:
        print("| `%s` | %s | esperado | %s | %s |" % (limpo, contato, achou[0], achou[1]))
    else:
        novos.append(limpo)
        print("| `%s` | %s | **NOVO** | - | - |" % (limpo, contato))
print()
if novos:
    print("%d destino(s) fora de `iso/config/rede-destinos.conf`. Se for legitimo, documente o motivo e acrescente a regra; "
          "se nao, desligue o componente." % len(novos))
    for n in novos:
        print("novo: " + n, file=sys.stderr)
    sys.exit(10)
print("Todos os destinos estao em `iso/config/rede-destinos.conf`.")
PY
