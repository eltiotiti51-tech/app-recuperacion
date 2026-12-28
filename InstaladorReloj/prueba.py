"""Prueba la firma de la app del reloj con un certificado inventado.

prueba.py crear <carpeta>       prepara un certificado y un permiso de mentira
prueba.py revisar <programa>    recalcula cada huella de la firma y la compara
"""
import datetime
import hashlib
import pathlib
import plistlib
import struct
import subprocess
import sys


def crear(c):
    c.mkdir(parents=True, exist_ok=True)

    def ssl(*a):
        return subprocess.run(["openssl", *a], cwd=c, check=True, capture_output=True).stdout

    (c / "req.cnf").write_text("[req]\nprompt=no\ndistinguished_name=d\n[d]\nCN=Prueba\nOU=TEAM123456\n")
    ssl("req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", "k.pem", "-out", "c.pem", "-days", "30", "-config", "req.cnf")
    ssl("x509", "-in", "c.pem", "-outform", "der", "-out", "c.der")
    ssl("pkcs8", "-topk8", "-nocrypt", "-in", "k.pem", "-outform", "der", "-out", "k.der")
    hoy = datetime.datetime(2026, 12, 28)
    (c / "p.plist").write_bytes(plistlib.dumps({
        "Name": "Prueba", "UUID": "A", "TeamIdentifier": ["TEAM123456"], "ApplicationIdentifierPrefix": ["TEAM123456"],
        "CreationDate": hoy, "ExpirationDate": hoy + datetime.timedelta(7),
        "DeveloperCertificates": [(c / "c.der").read_bytes()], "ProvisionedDevices": ["abc123"],
        "Entitlements": {"application-identifier": "TEAM123456.cl.casanueva.zenit.reloj.TEAM123456",
                         "com.apple.developer.healthkit": True, "get-task-allow": True}}))
    ssl("cms", "-sign", "-nodetach", "-binary", "-in", "p.plist", "-signer", "c.pem", "-inkey", "k.pem",
        "-outform", "der", "-out", "p.mobileprovision")


def revisar(ruta):
    d = ruta.read_bytes()
    if d[:4] == bytes.fromhex("cafebabe"):
        partes = [struct.unpack(">iiIII", d[8 + 20 * i:28 + 20 * i])[2:4] for i in range(struct.unpack(">I", d[4:8])[0])]
    else:
        partes = [(0, len(d))]
    vistos = []
    for ini, largo in partes:
        s = d[ini:ini + largo]
        marca, cpu, sub = struct.unpack("<Iii", s[:12])
        o, firma = {0xFEEDFACE: 28, 0xFEEDFACF: 32}[marca], None
        for _ in range(struct.unpack("<I", s[16:20])[0]):
            orden, n = struct.unpack("<II", s[o:o + 8])
            if orden == 0x1D:
                firma = struct.unpack("<II", s[o + 8:o + 16])
            o += n
        assert firma, "una parte quedó sin firma"
        b = s[firma[0]:sum(firma)]
        tipos = []
        for k in range(struct.unpack(">I", b[8:12])[0]):
            tipo, p = struct.unpack(">II", b[12 + 8 * k:20 + 8 * k])
            tipos.append(tipo)
            if tipo not in (0, 0x1000):
                continue
            t = b[p:]
            _, _, _, _, tabla, _, _, cuantas, limite = struct.unpack(">9I", t[:36])
            alto, metodo, pag = t[36], {1: hashlib.sha1, 2: hashlib.sha256}[t[37]], 1 << t[39]
            assert limite == firma[0] and cuantas == -(-limite // pag)
            for j in range(cuantas):
                assert metodo(s[j * pag:min((j + 1) * pag, limite)]).digest()[:alto] == t[tabla + j * alto:tabla + (j + 1) * alto], (cpu, j)
        assert {0, 5, 0x10000} <= set(tipos), f"faltan partes de la firma: {tipos}"
        vistos.append((cpu, sub))
        print("parte", cpu, sub, "huellas correctas")
    assert (12, 12) in vistos, "falta la parte del Series 3 (armv7k)"


{"crear": crear, "revisar": revisar}[sys.argv[1]](pathlib.Path(sys.argv[2]))
