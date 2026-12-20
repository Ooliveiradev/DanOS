// SPDX-License-Identifier: MIT
#include "updatesbackend.h"

#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>
#include <QStringList>

namespace
{
// Caminho do programa: o que ja e um caminho absoluto (ou relativo com barra) vale se for executavel; um nome
// simples e procurado no PATH. Vazio se nao existe.
QString resolveProgram(const QString &program)
{
    if (program.isEmpty()) {
        return {};
    }
    if (program.contains(QLatin1Char('/'))) {
        const QFileInfo info(program);
        return info.isFile() && info.isExecutable() ? info.absoluteFilePath() : QString();
    }
    return QStandardPaths::findExecutable(program);
}
} // namespace

namespace
{
// Os padroes da maquina; so os testes de janela os trocam (useForTesting).
QString &defaultProgram()
{
    static QString value = QString::fromLatin1(UpdatesBackend::kDefaultProgram);
    return value;
}
QString &defaultRebootFile()
{
    static QString value = QString::fromLatin1(UpdatesBackend::kDefaultRebootFile);
    return value;
}
} // namespace

void UpdatesBackend::useForTesting(const QString &program, const QString &rebootFile)
{
    defaultProgram() = program;
    defaultRebootFile() = rebootFile;
}

void UpdatesBackend::resetForTesting()
{
    useForTesting(QString::fromLatin1(kDefaultProgram), QString::fromLatin1(kDefaultRebootFile));
}

UpdatesBackend::UpdatesBackend(QObject *parent)
    : UpdatesBackend(defaultProgram(), defaultRebootFile(), parent)
{
}

UpdatesBackend::UpdatesBackend(const QString &program, const QString &rebootFile, QObject *parent)
    : QObject(parent)
    , m_program(program)
    , m_rebootFile(rebootFile)
{
    refresh();
}

void UpdatesBackend::refresh()
{
    // Existencia do arquivo e o contrato do update-notifier (/var/run/reboot-required); o conteudo e so um texto.
    const bool available = !resolveProgram(m_program).isEmpty();
    const bool reboot = !m_rebootFile.isEmpty() && QFileInfo::exists(m_rebootFile);
    if (available == m_discoverAvailable && reboot == m_rebootRequired) {
        return;
    }
    m_discoverAvailable = available;
    m_rebootRequired = reboot;
    Q_EMIT changed();
}

bool UpdatesBackend::openDiscoverUpdates()
{
    const QString path = resolveProgram(m_program);
    // `--mode update` abre a secao Atualizacoes do Discover (modo "Update" de --listmodes). Processo desanexado: fechar
    // as Configuracoes nao fecha o Discover, e o app nao espera por ele.
    const bool started = !path.isEmpty() && QProcess::startDetached(path, {QStringLiteral("--mode"), QStringLiteral("update")});
    const bool failed = !started;
    if (failed != m_launchFailed) {
        m_launchFailed = failed;
        Q_EMIT changed();
    }
    refresh();
    return started;
}
