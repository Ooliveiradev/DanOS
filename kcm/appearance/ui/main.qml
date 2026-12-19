// SPDX-License-Identifier: MIT
// Pagina do modulo de Aparencia no KCM. O conteudo fica em AppearancePage.qml, que
// nao depende do KCM e por isso roda tambem nos testes QML e em outros hospedeiros.
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    AppearancePage {
        backend: kcm.backend
    }
}