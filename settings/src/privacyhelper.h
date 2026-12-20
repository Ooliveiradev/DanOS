// SPDX-License-Identifier: MIT
// Auxiliar privilegiado do "Desligar tudo" da pagina Privacidade (CF18, #142). Roda como root, pelo pkexec, so depois da acao
// polkit org.danos.settings.privacy.disable-collectors (auth_admin_keep: aviso e senha de administrador).
//
// E uma FRONTEIRA DE PRIVILEGIO: tudo o que vem do processo do usuario e hostil. Por isso:
//  - nao recebe argumento nem le variavel de ambiente nem entrada padrao: com qualquer argumento, recusa e sai;
//  - a lista de coletores vem do coletores.json INSTALADO (pasta de root, que o usuario nao grava), nunca do usuario, e o
//    auxiliar confere o dono e as permissoes do arquivo e da pasta;
//  - cada comando de desligamento e validado de novo aqui, com formato fechado por programa (sed, systemctl, pro); se UM
//    comando for recusado, nada roda (falha fechada);
//  - o programa e procurado so em pastas fixas do sistema (nunca no PATH do usuario) e roda com ambiente proprio, sem shell;
//  - so os coletores com needsAdmin: true sao tratados (os demais o usuario desliga com a conta dele).
// Saida: uma linha "<id>=<ok|absent|failed>" por coletor tratado. Codigo de saida: 0 tudo certo, 1 algum falhou, 2 recusado.
#pragma once

#include <QList>
#include <QString>
#include <QStringList>
#include <cstdio>
#include <functional>

namespace PrivacyHelper
{
struct Action {
    QString id;
    QString package;
    QStringList argv;
    QStringList readFiles; // arquivos que o coletor le (vazio se a leitura e por comando)
};

struct Options {
    QString collectorsFile;
    QString dpkgStatus = QStringLiteral("/var/lib/dpkg/status");
    QStringList programDirs = {QStringLiteral("/usr/sbin"), QStringLiteral("/usr/bin"), QStringLiteral("/sbin"), QStringLiteral("/bin")};
    // Pasta onde o sed pode mexer (producao: /etc/). So os testes trocam.
    QString sedDir = QStringLiteral("/etc/");
    // Producao: o arquivo e a pasta dele sao de root e ninguem mais grava. So os testes desligam isto.
    bool requireRootOwned = true;
    int timeoutMs = 30000;
};

struct Outcome {
    QString id;
    QString status; // "ok", "absent" ou "failed"
};

// Executa `program` (caminho absoluto) com `args`. Devolve o codigo de saida, ou -1 se nao rodou, morreu por sinal ou estourou
// o tempo. Os testes trocam esta funcao por um falso.
using Runner = std::function<int(const QString &program, const QStringList &args, int timeoutMs)>;

// "" se o comando e permitido; senao o motivo. O formato aceito, e so ele: sed -i -e s/^CHAVE=.*/CHAVE=valor/ /etc/arquivo,
// systemctl mask <unidade>... e pro config set apt_news=false.
QString argvProblem(const QStringList &argv, const QString &sedDir = QStringLiteral("/etc/"));

// Le e valida a lista (coletores.json instalado). Falha (false, com o motivo) se qualquer coisa estiver fora do esquema.
bool loadActions(const Options &options, QList<Action> *actions, QString *error);

// Desliga cada coletor. Ja validado por loadActions.
QList<Outcome> apply(const QList<Action> &actions, const Options &options, const Runner &runner);

// Executa de ponta a ponta: confere que nao ha argumento, carrega, aplica e imprime. Devolve o codigo de saida.
int run(int argc, const Options &options, const Runner &runner, std::FILE *out, std::FILE *err);

// Roda o programa de verdade (fork e execve, sem shell, ambiente minimo, saida descartada, tempo maximo).
Runner systemRunner();
} // namespace PrivacyHelper
