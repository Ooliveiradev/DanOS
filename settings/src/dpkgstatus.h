// SPDX-License-Identifier: MIT
// Se um pacote esta instalado, lendo o arquivo de estado do dpkg (/var/lib/dpkg/status) como texto: sem processo, sem shell
// e sem rede. Usado pelo leitor de estado da pagina Privacidade e pelo auxiliar privilegiado (CF18, #142).
#pragma once

#include <QByteArray>
#include <QFile>
#include <QString>

namespace DpkgStatus
{
enum class Package {
    Installed,
    NotInstalled,
    Unknown, // o arquivo nao pode ser lido
};

inline Package query(const QString &statusFile, const QString &name)
{
    QFile f(statusFile);
    if (name.isEmpty() || !f.open(QIODevice::ReadOnly)) {
        return Package::Unknown;
    }
    const QByteArray wanted = "Package: " + name.toUtf8();
    bool inWanted = false;
    while (!f.atEnd()) {
        QByteArray line = f.readLine();
        while (line.endsWith('\n') || line.endsWith('\r')) {
            line.chop(1);
        }
        // Linha vazia separa os blocos; linha que comeca com espaco continua o campo anterior.
        if (line.isEmpty()) {
            inWanted = false;
        } else if (line.startsWith("Package: ")) {
            inWanted = (line == wanted);
        } else if (inWanted && line.startsWith("Status: ")) {
            // "install ok installed" (e "hold ok installed"); "deinstall ok config-files" e "install ok not-installed" nao contam.
            return line.endsWith(" ok installed") ? Package::Installed : Package::NotInstalled;
        }
    }
    return Package::NotInstalled;
}
} // namespace DpkgStatus
