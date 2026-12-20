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
using SavedState = TextScaleBackend::SavedState;

// Uma fonte do Plasma: onde mora no kdeglobals, a familia e o tamanho (em pontos) a 100%. Os padroes sao os do
// plasma-integration (kfontsettingsdata.cpp) e do kcm_fonts (fontssettings.kcfg) do Plasma 6.6. Eles so valem como
// base quando o usuario nunca mexeu na fonte: se ele a ajustou, o tamanho dele e a base (ver readState).
struct Role {
    const char *group;
    const char *key;
    const char *family;
    double base;
    bool fixedPitch;
    // `taskbarFont` so existe se o tema do usuario a define (o kcm_fonts nao a grava): sem a chave, nao se cria.
    bool onlyIfPresent;
};

// A primeira e a fonte geral: a previa parte dela.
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

// O estado guardado fica no arquivo do usuario, ao lado do kdeglobals (nao no kdeglobals: nao e configuracao do Plasma).
const char *const kStateFile = "danos-settings-textscalerc";
const char *const kStateGroup = "State";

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

bool sameSize(double a, double b)
{
    return qAbs(a - b) < 0.001;
}

// Fonte nova para o papel: a familia e o resto do texto ficam como estao; so o tamanho muda. Sem fonte gravada,
// parte do padrao do papel.
QString scaledFont(const Role &role, const QString &current, double size)
{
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

// O que o kdeglobals (usuario e sistema) diz hoje de uma fonte.
struct Current {
    bool present = false; // ha chave
    bool scalable = true; // false: tamanho em pixels ou ilegivel; a pagina nao mexe nessa fonte
    double size = 0; // pontos; o padrao do papel se nao ha chave
    QString raw;
};

Current currentOf(KConfig &config, const Role &role)
{
    Current c;
    c.raw = readRaw(config, role);
    c.present = !c.raw.isEmpty();
    if (!c.present) {
        c.size = role.base;
        return c;
    }
    c.size = pointSizeOf(c.raw);
    c.scalable = c.size > 0;
    return c;
}

// Codificacao de base e tamanho aplicado no estado guardado: o tamanho em pontos; -1 para fonte opcional ausente;
// 0 para fonte que a pagina nao escala.
double encoded(const Role &role, const Current &c)
{
    if (!c.present && role.onlyIfPresent) {
        return -1;
    }
    return c.scalable ? c.size : 0;
}

SavedState loadState()
{
    KConfig config(QString::fromLatin1(kStateFile), KConfig::SimpleConfig);
    const KConfigGroup group = config.group(QString::fromLatin1(kStateGroup));
    SavedState s;
    s.percent = group.readEntry("percent", 0);
    s.exists = s.percent > 0;
    for (const Role &role : kRoles) {
        const double base = group.readEntry(QStringLiteral("base.") + QLatin1String(role.key), -2.0);
        const double applied = group.readEntry(QStringLiteral("applied.") + QLatin1String(role.key), -2.0);
        if (base < -1 || applied < -1) {
            s.exists = false; // faltou um valor: estado incompleto vale como nenhum
        }
        s.base.append(base);
        s.applied.append(applied);
    }
    return s;
}

bool saveState(const SavedState &s)
{
    KConfig config(QString::fromLatin1(kStateFile), KConfig::SimpleConfig);
    KConfigGroup group = config.group(QString::fromLatin1(kStateGroup));
    if (!s.exists || s.base.size() != kRoleCount || s.applied.size() != kRoleCount) {
        group.deleteGroup();
    } else {
        group.writeEntry("percent", s.percent);
        for (int i = 0; i < kRoleCount; ++i) {
            group.writeEntry(QStringLiteral("base.") + QLatin1String(kRoles[i].key), s.base.at(i));
            group.writeEntry(QStringLiteral("applied.") + QLatin1String(kRoles[i].key), s.applied.at(i));
        }
    }
    return config.sync();
}

// O estado guardado vale enquanto cada fonte esta no tamanho que a pagina aplicou. Se o usuario mexeu em uma (no
// systemsettings, por exemplo), o estado perde o sentido e o que esta na tela passa a ser o 100%.
bool stateMatches(const SavedState &s, const QList<Current> &current)
{
    if (!s.exists || s.base.size() != kRoleCount || s.applied.size() != kRoleCount) {
        return false;
    }
    for (int i = 0; i < kRoleCount; ++i) {
        const double applied = s.applied.at(i);
        const Current &c = current.at(i);
        if (applied == 0) {
            continue; // fonte que a pagina nao escala
        }
        if (applied < 0) {
            if (c.present) {
                return false;
            }
            continue;
        }
        if (kRoles[i].onlyIfPresent && !c.present) {
            return false;
        }
        if (!c.scalable || !sameSize(c.size, applied)) {
            return false;
        }
    }
    return true;
}

// Escala unica de todas as fontes sobre os padroes do Plasma (um passo valido), ou 0.
int uniformDefaultPercent(const QList<Current> &current)
{
    int common = -1;
    for (int i = 0; i < kRoleCount; ++i) {
        const Role &role = kRoles[i];
        const Current &c = current.at(i);
        if (role.onlyIfPresent && !c.present) {
            continue;
        }
        if (!c.scalable) {
            return 0;
        }
        const double ratio = c.size / role.base * 100.0;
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
    return TextScaleBackend::isValidPercent(common) ? common : 0;
}

// A escala atual e a base de cada fonte (a que a escala multiplica):
//  1. o estado guardado, se as fontes ainda estao como a pagina as deixou: a base de antes da primeira escala;
//  2. senao, se todas seguem uma escala sobre os padroes do Plasma (ex.: instalacao ja escalada): os padroes;
//  3. senao (fontes ajustadas uma a uma): o tamanho de cada uma agora, que passa a ser o 100% (escala 0).
struct Reading {
    int percent = 0;
    QList<double> base;
    QList<Current> current;
};

Reading readState(KConfig &effective)
{
    Reading r;
    for (const Role &role : kRoles) {
        r.current.append(currentOf(effective, role));
    }
    const SavedState saved = loadState();
    if (stateMatches(saved, r.current)) {
        r.percent = saved.percent;
        r.base = saved.base;
        return r;
    }
    r.percent = uniformDefaultPercent(r.current);
    for (int i = 0; i < kRoleCount; ++i) {
        const Current &c = r.current.at(i);
        if (r.percent > 0) {
            r.base.append(!c.present && kRoles[i].onlyIfPresent ? -1 : kRoles[i].base);
        } else {
            r.base.append(encoded(kRoles[i], c));
        }
    }
    return r;
}
} // namespace

TextScaleBackend::TextScaleBackend(QObject *parent)
    : QObject(parent)
{
    m_ticker.setInterval(1000);
    connect(&m_ticker, &QTimer::timeout, this, &TextScaleBackend::tick);
    refreshPercent();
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

double TextScaleBackend::scaledSize(double base, int percent)
{
    if (percent == 100) {
        return base; // a base exata, sem arredondar: 100% desfaz a escala sem perda
    }
    return qRound(base * percent / 100.0 * 2.0) / 2.0;
}

double TextScaleBackend::previewPointSize(int percent) const
{
    return scaledSize(m_basePoint, percent);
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

void TextScaleBackend::refreshPercent()
{
    KConfig config(QStringLiteral("kdeglobals"));
    const Reading r = readState(config);
    const double basePoint = r.base.at(0) > 0 ? r.base.at(0) : kBasePointSize;
    if (r.percent != m_percent || !sameSize(basePoint, m_basePoint)) {
        m_percent = r.percent;
        m_basePoint = basePoint;
        Q_EMIT percentChanged();
    }
}

void TextScaleBackend::reload()
{
    refreshPercent();
}

// O Qt dos aplicativos com o plasma-integration le as fontes de novo ao receber este sinal (o mesmo que o kcm_fonts
// envia ao salvar). A gravacao com KConfig::Notify avisa tambem os que observam o kdeglobals (org.kde.kconfig.notify).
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

    const Reading reading = readState(effective);
    const SavedState stateBefore = loadState();

    // Ponto de partida da primeira mudanca da sequencia: Reverter volta a ele.
    QList<std::optional<QString>> before;
    if (!m_pending) {
        for (const Role &role : kRoles) {
            const KConfigGroup group = user.group(QString::fromLatin1(role.group));
            before.append(group.hasKey(role.key) ? std::optional<QString>(group.readEntry(role.key, QString())) : std::nullopt);
        }
    }

    // Cada fonte vai a base x escala (a base guardada, nao o tamanho de agora: aplicar 125% duas vezes nao da 156%).
    // Fonte que ja esta no tamanho certo nao e regravada.
    SavedState next;
    next.exists = true;
    next.percent = percent;
    next.base = reading.base;
    bool changed = false;
    for (int i = 0; i < kRoleCount; ++i) {
        const Role &role = kRoles[i];
        const double base = reading.base.at(i);
        if (base <= 0) {
            next.applied.append(base); // opcional ausente ou fonte que a pagina nao escala
            continue;
        }
        const double target = scaledSize(base, percent);
        next.applied.append(target);
        if (sameSize(target, reading.current.at(i).size)) {
            continue;
        }
        user.group(QString::fromLatin1(role.group)).writeEntry(role.key, scaledFont(role, reading.current.at(i).raw, target), KConfig::Persistent | KConfig::Notify);
        changed = true;
    }

    // O estado vai primeiro: se nao der para guarda-lo, nada muda; se as fontes falharem depois, ele volta ao de antes.
    if (!saveState(next)) {
        setError(i18n("The text size could not be saved."));
        return false;
    }
    if (changed && !user.sync()) {
        saveState(stateBefore);
        setError(i18n("The text size could not be saved."));
        return false;
    }
    if (!changed && !m_pending) {
        // So adotou os tamanhos de agora como 100%: nada mudou na tela, entao nao ha o que manter ou reverter.
        refreshPercent();
        return true;
    }
    if (!m_pending) {
        m_snapshot = before;
        m_stateSnapshot = stateBefore;
    }
    if (changed) {
        notifyApplications();
    }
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
    m_stateSnapshot = SavedState();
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

// Desfaz a sequencia: cada fonte volta ao que o arquivo do usuario tinha (ou perde a chave que nao tinha) e o estado
// guardado volta ao de antes.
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
    if (!saveState(m_stateSnapshot)) {
        qWarning("danos-settings: could not restore the saved text scale");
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
