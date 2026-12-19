// SPDX-License-Identifier: MIT
#include "recentstore.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>

QString RecentStore::defaultPath(const QString &appId)
{
    QString base = qEnvironmentVariable("XDG_STATE_HOME");
    // A especificacao XDG manda ignorar caminho relativo.
    if (base.isEmpty() || !QDir::isAbsolutePath(base)) {
        base = QDir::homePath() + QStringLiteral("/.local/state");
    }
    return base + QLatin1Char('/') + appId + QStringLiteral("/recentes.json");
}

RecentStore::RecentStore(const QString &path)
    : m_path(path)
{
    load();
}

void RecentStore::load()
{
    m_ids.clear();
    if (m_path.isEmpty()) {
        return;
    }
    QFile f(m_path);
    if (!f.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    // Arquivo estragado ou de outra versao: comeca vazio, sem erro para o usuario.
    if (!doc.isObject() || doc.object().value(QStringLiteral("version")).toInt() != 1) {
        return;
    }
    for (const QJsonValue &v : doc.object().value(QStringLiteral("recent")).toArray()) {
        if (v.isString() && !v.toString().isEmpty() && !m_ids.contains(v.toString()) && m_ids.size() < kMax) {
            m_ids << v.toString();
        }
    }
}

void RecentStore::save() const
{
    if (m_path.isEmpty()) {
        return;
    }
    const QString dir = QFileInfo(m_path).absolutePath();
    const bool dirExisted = QFileInfo::exists(dir);
    if (!QDir().mkpath(dir)) {
        return;
    }
    if (!dirExisted) {
        // Pasta do app criada agora: so o dono entra (o arquivo ja e 0600).
        QFile::setPermissions(dir, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
    }
    QSaveFile f(m_path);
    if (!f.open(QIODevice::WriteOnly)) {
        return;
    }
    f.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);
    const QJsonObject root{{QStringLiteral("version"), 1}, {QStringLiteral("recent"), QJsonArray::fromStringList(m_ids)}};
    f.write(QJsonDocument(root).toJson(QJsonDocument::Indented));
    f.commit();
}

void RecentStore::add(const QString &id)
{
    if (id.isEmpty()) {
        return;
    }
    m_ids.removeAll(id);
    m_ids.prepend(id);
    while (m_ids.size() > kMax) {
        m_ids.removeLast();
    }
    save();
}

void RecentStore::remove(const QString &id)
{
    if (m_ids.removeAll(id) > 0) {
        save();
    }
}

void RecentStore::clear()
{
    m_ids.clear();
    if (m_path.isEmpty() || !QFile::exists(m_path)) {
        return;
    }
    // Se o arquivo nao puder ser removido, grava a lista vazia: os recentes nao voltam na proxima abertura.
    if (!QFile::remove(m_path)) {
        save();
    }
}
