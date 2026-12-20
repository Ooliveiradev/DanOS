// SPDX-License-Identifier: MIT
#include "findshortcut.h"

#include <QCoreApplication>
#include <QKeyEvent>
#include <QKeySequence>
#include <QQuickItem>
#include <QQuickWindow>
#include <QVariant>

FindShortcut::FindShortcut(QQuickWindow *window)
    : QObject(window)
    , m_window(window)
{
    // O ShortcutOverride vai para o item com o foco, que pode ser de um KCM hospedado (outro
    // contexto QML): so o filtro da aplicacao ve todos.
    QCoreApplication::instance()->installEventFilter(this);
}

bool FindShortcut::belongsToWindow(QObject *object) const
{
    if (!m_window || !object) {
        return false;
    }
    if (object == m_window) {
        return true;
    }
    const auto *item = qobject_cast<QQuickItem *>(object);
    return item && item->window() == m_window;
}

bool FindShortcut::isFree() const
{
    QVariant free;
    if (!QMetaObject::invokeMethod(m_window, "findIsFree", Q_RETURN_ARG(QVariant, free))) {
        return false;
    }
    return free.toBool();
}

bool FindShortcut::eventFilter(QObject *watched, QEvent *event)
{
    const QEvent::Type type = event->type();
    if (type != QEvent::ShortcutOverride && type != QEvent::KeyPress) {
        return false;
    }
    auto *key = static_cast<QKeyEvent *>(event);
    if (!key->matches(QKeySequence::Find) || !belongsToWindow(watched)) {
        if (type == QEvent::KeyPress) {
            m_pending = false;
        }
        return false;
    }
    if (type == QEvent::ShortcutOverride) {
        m_pending = isFree();
        if (m_pending) {
            // Aceito: o Qt nao procura atalho para a tecla e a entrega como KeyPress.
            key->accept();
            return true;
        }
        return false;
    }
    if (!m_pending) {
        return false;
    }
    m_pending = false;
    QMetaObject::invokeMethod(m_window, "focusSearch");
    key->accept();
    return true;
}
