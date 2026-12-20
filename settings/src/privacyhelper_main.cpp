// SPDX-License-Identifier: MIT
// danos-privacy-disable: o auxiliar privilegiado do "Desligar tudo" (ver privacyhelper.h). Sem Qt Application, sem argumentos,
// sem variavel de ambiente: tudo o que importa (a lista, as pastas) e fixo na compilacao.
#include "privacyhelper.h"

#include <cstdio>
#include <sys/stat.h>
#include <unistd.h>

#ifndef DANOS_PRIVACY_COLLECTORS_FILE
#error "DANOS_PRIVACY_COLLECTORS_FILE precisa vir do CMake"
#endif

int main(int argc, char **)
{
    // So o pkexec, depois da acao polkit, deixa chegar aqui como root.
    if (::geteuid() != 0) {
        std::fputs("danos-privacy-disable: so roda como administrador (pela acao polkit org.danos.settings.privacy.disable-collectors)\n", stderr);
        return 2;
    }
    ::umask(022);
    PrivacyHelper::Options options;
    options.collectorsFile = QStringLiteral(DANOS_PRIVACY_COLLECTORS_FILE);
    return PrivacyHelper::run(argc, options, PrivacyHelper::systemRunner(), stdout, stderr);
}
