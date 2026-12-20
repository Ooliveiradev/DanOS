// SPDX-License-Identifier: MIT
#include "textscalebackend.h"

#include <KConfig>
#include <KConfigGroup>
#include <KLocalizedString>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QStringList>
#include <QtMath>

namespace
{
// Uma fonte do Plasma: onde mora no kdeglobals, a familia e o tamanho (em pontos) a 100%. Os padroes sao os do
// plasma-integration (kfontsettingsdata.cpp) e do kcm_fonts (fontssettings.kcfg) do Plasma 6.6.
struct Role {
    const char *group;
    const char *key;
    const char *family;
    double base;
    bool fixedPitch;
    // `taskbarFont` so existe se o tema do usuario a define (o kcm_fonts nao a grava): sem a chave, nao se cria.
    bool onlyIfPresent;
};

const Role kRoles[] = {
    {"General", "font", "Noto Sans", 10, false, false},
    {"General", "fixed", "Hack", 10, true, false},
    {"General", "smallestReadableFont", "Noto Sans", 8, false, false},
    {"General", "toolBarFont", "Noto Sans", 10, false, false},
    {"General", "menuFont", "Noto Sans", 10, false, false},
    {"WM", "activeFont", "Noto Sans", 10, false, false},
    {"General", "taskbarFont", "Noto Sans", 10, false, true},
};
constexpr int kRoleCount = int(sizeof(kRoles) / sizeof(kRoles[0]));

// Tamanho em pontos de uma fonte gravada como texto do QFont ("familia,tamanho,..."); 0 se nao der para ler
// (fonte definida em pixels, texto vazio ou quebrado).
double pointSizeOf(const QString &font)
{
    const QStringList fields = font.split(QLatin1Char(','));
    if (fields.size() < 2) {
        return 0;
    }
    bool ok = false;
    const double size = fields.at(1).toDouble(&ok);
    return ok && size > 0 ? size : 0;
}

QString sizeText(double size)
{
    return QString::number(size, 'g', 6);
}

// Fonte nova para o papel: a familia e o resto do texto ficam como estao; so o tamanho muda. Sem fonte gravada
// (ou sem tamanho legivel), parte do padrao do papel.
QString scaledFont(const Role &role, const QString &current, int percent)
{
    const double size = role.base * percent / 100.0;
    QStringList fields = current.split(QLatin1Char(','));
    if (!current.isEmpty() && fields.size() >= 3 && pointSizeOf(current) > 0) {
        fields[1] = sizeText(size);
        return fields.join(QLatin1Char(','));
    }
    // Formato do QFont::toString() do Qt 6 (o mesmo que o Plasma grava): familia, pontos, pixels (-1), dica de
    // estilo (5 qualquer, 7 monoespacada), peso (400), estilo, sublinhado, riscado, passo fixo e os campos restantes.
    const QString family = (!current.isEmpty() && !fields.first().isEmpty()) ? fields.first() : QString::fromLatin1(role.family);
    return QStringLiteral("%1,%2,-1,%3,400,0,0,0,%4,0,0,0,0,0,0,1").arg(family, sizeText(size), role.fixedPitch ? QStringLiteral("7") : QStringLiteral("5"), role.fixedPitch ? QStringLiteral("1") : QStringLiteral("0"));
}

QString readRaw(KConfig &config, const Role &role)
{
    return config.group(QString::fromLatin1(role.group)).readEntry(role.key, QString());
}
} // namespace

TextScaleBackend::TextScaleBackend(QObject *parent)
    : QObject(parent)
{
    m_ticker.setInterval(1000);
    connect(&m_ticker, &QTimer::timeout, this, &TextScaleBackend::tick);
    m_percent = readPercent();
}

TextScaleBackend::~TextScaleBackend()
{
    // Pagina fechada sem Manter nem Reverter: vale a decisao do dono (reverter sem escolha).
    if (m_pending) {
        restore();
    }
}

bool TextScaleBackend::isValidPercent(int percent)
{
    return percent >= kMinPercent && percent <= kMaxPercent && (percent - kMinPercent) % kStepPercent == 0;
}

void TextScaleBackend::setKeepSeconds(int seconds)
{
    m_keepSeconds = qMax(1, seconds);
}

void TextScaleBackend::setError(const QString &text)
{
    if (text != m_error) {
        m_error = text;
        Q_EMIT errorChanged();
    }
}

// A escala unica de todas as fontes, ou 0. Le o kdeglobals inteiro (usuario e sistema), como os aplicativos.
int TextScaleBackend::readPercent() const
{
    KConfig config(QStringLiteral("kdeglobals"));
    int common = -1;
    for (const Role &role : kRoles) {
        const QString raw = readRaw(config, role);
        double size = 0;
        if (raw.isEmpty()) {
            if (role.onlyIfPresent) {
                continue;
            }
            size = role.base; // sem chave, o Plasma usa o padrao do papel
        } else {
            size = pointSizeOf(raw);
            if (size <= 0) {
                return 0;
            }
        }
        const double ratio = size / role.base * 100.0;
        const int rounded = qRound(ratio);
        if (qAbs(ratio - rounded) > 0.01) {
            return 0;
        }
        if (common < 0) {
            common = rounded;
        } else if (common != rounded) {
            return 0;
        }
    }
    return common < 0 ? 0 : common;
}

void TextScaleBackend::refreshPercent()
{
    const int now = readPercent();
    if (now != m_percent) {
        m_percent = now;
        Q_EMIT percentChanged();
    }
}

void TextScaleBackend::reload()
{
    refreshPercent();
}

// O Qt dos aplicativos com o plasma-integration relê as fontes ao receber este sinal (o mesmo que o kcm_fonts envia ao
// salvar). A gravacao com KConfig::Notify avisa tambem os que observam o kdeglobals (org.kde.kconfig.notify).
void TextScaleBackend::notifyApplications()
{
    QDBusMessage message = QDBusMessage::createSignal(QStringLiteral("/KDEPlatformTheme"), QStringLiteral("org.kde.KDEPlatformTheme"), QStringLiteral("refreshFonts"));
    QDBusConnection::sessionBus().send(message);
}

bool TextScaleBackend::apply(int percent)
{
    if (!isValidPercent(percent)) {
        setError(i18n("This text size is not available."));
        return false;
    }
    setError(QString());
    refreshPercent();
    if (percent == m_percent && !m_pending) {
        return true; // ja esta assim: nada a gravar nem a confirmar
    }

    // Leitura com as camadas do sistema; gravacao so no arquivo do usuario (sem marcas de remocao nas camadas).
    KConfig effective(QStringLiteral("kdeglobals"));
    KConfig user(QStringLiteral("kdeglobals"), KConfig::SimpleConfig);
    for (const Role &role : kRoles) {
        if (effective.group(QString::fromLatin1(role.group)).isEntryImmutable(role.key)) {
            setError(i18n("The text size is locked by the system administrator."));
            return false;
        }
    }

    // Ponto de partida da primeira mudanca da sequencia: Reverter volta a ele.
    QList<std::optional<QString>> before;
    if (!m_pending) {
        for (const Role &role : kRoles) {
            const KConfigGroup group = user.group(QString::fromLatin1(role.group));
            before.append(group.hasKey(role.key) ? std::optional<QString>(group.readEntry(role.key, QString())) : std::nullopt);
        }
    }

    for (const Role &role : kRoles) {
        const QString current = readRaw(effective, role);
        if (role.onlyIfPresent && current.isEmpty()) {
            continue;
        }
        user.group(QString::fromLatin1(role.group)).writeEntry(role.key, scaledFont(role, current, percent), KConfig::Persistent | KConfig::Notify);
    }
    if (!user.sync()) {
        setError(i18n("The text size could not be saved."));
        return false;
    }
    if (!m_pending) {
        m_snapshot = before;
    }
    notifyApplications();
    refreshPercent();
    startCountdown();
    return true;
}

void TextScaleBackend::startCountdown()
{
    m_pending = true;
    m_secondsLeft = m_keepSeconds;
    m_ticker.start();
    Q_EMIT keepChanged();
}

void TextScaleBackend::stopCountdown()
{
    m_ticker.stop();
    m_pending = false;
    m_secondsLeft = 0;
    m_snapshot.clear();
    Q_EMIT keepChanged();
}

void TextScaleBackend::tick()
{
    if (!m_pending) {
        m_ticker.stop();
        return;
    }
    if (--m_secondsLeft <= 0) {
        revert(); // sem escolha no tempo: reverte
        return;
    }
    Q_EMIT keepChanged();
}

void TextScaleBackend::keep()
{
    if (m_pending) {
        stopCountdown();
    }
}

// Desfaz a sequencia: cada fonte volta ao que o arquivo do usuario tinha (ou perde a chave que nao tinha).
void TextScaleBackend::restore()
{
    KConfig user(QStringLiteral("kdeglobals"), KConfig::SimpleConfig);
    for (int i = 0; i < kRoleCount && i < m_snapshot.size(); ++i) {
        KConfigGroup group = user.group(QString::fromLatin1(kRoles[i].group));
        if (m_snapshot.at(i).has_value()) {
            group.writeEntry(kRoles[i].key, *m_snapshot.at(i), KConfig::Persistent | KConfig::Notify);
        } else {
            group.deleteEntry(kRoles[i].key, KConfig::Persistent | KConfig::Notify);
        }
    }
    if (!user.sync()) {
        qWarning("danos-settings: could not restore the previous text size");
    }
    notifyApplications();
}

void TextScaleBackend::revert()
{
    if (!m_pending) {
        return;
    }
    restore();
    stopCountdown();
    refreshPercent();
}
