// SPDX-License-Identifier: MIT
#pragma once

#include <QObject>
#include <QPointer>

class QQuickWindow;

// Ctrl+F (QKeySequence::Find) da janela das Configuracoes, tratado antes do mapa de atalhos do Qt (D4).
//
// Um `Shortcut` de QML com Ctrl+F nao funciona aqui: o Kirigami.SearchField registra o proprio Ctrl+F, e
// um KCM hospedado pode registrar outro; com dois atalhos iguais ativos o Qt nao dispara nenhum
// (ambiguidade) e ainda consome a tecla. Este filtro aceita o ShortcutOverride da tecla quando a janela
// diz que o atalho esta livre (`findIsFree()` do Main.qml) e, na tecla que vem a seguir, chama
// `focusSearch()`. Fora disso (foco num popup ou dialogo, ou no campo de busca do proprio KCM) nao
// faz nada, e o Qt segue o caminho normal.
class FindShortcut : public QObject
{
    Q_OBJECT

public:
    // Filtra os eventos da aplicacao que vao para `window` e morre com ela.
    explicit FindShortcut(QQuickWindow *window);

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    bool belongsToWindow(QObject *object) const;
    bool isFree() const;

    QPointer<QQuickWindow> m_window;
    // O ShortcutOverride desta tecla foi aceito: a tecla que vem a seguir e nossa.
    bool m_pending = false;
};
