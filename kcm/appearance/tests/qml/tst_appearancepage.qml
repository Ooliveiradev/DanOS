// SPDX-License-Identifier: MIT
// Testes da pagina de Aparencia (Qt Quick Test, offscreen). O `host` vem de
// tst_appearancepage.cpp: prepara o duble do CLI e devolve as chamadas feitas.
import QtQuick
import QtTest
import "../../ui"

Item {
    id: root
    width: 900
    height: 700

    Component {
        id: pageComponent
        AppearancePage {}
    }

    TestCase {
        id: tc
        name: "AppearancePage"
        when: windowShown

        property var page: null
        property var backend: null

        // Procura por objectName na arvore (itens, objetos nao visuais, rodape do dialogo).
        function find(obj, name, depth) {
            if (!obj)
                return null;
            if (depth === undefined)
                depth = 0;
            if (depth > 12)
                return null;
            if (obj.objectName === name)
                return obj;
            const lists = [obj.data, obj.children, obj.contentChildren];
            for (const list of lists) {
                if (!list)
                    continue;
                for (let i = 0; i < list.length; ++i) {
                    const found = find(list[i], name, depth + 1);
                    if (found)
                        return found;
                }
            }
            for (const key of ["contentItem", "footer"]) {
                if (obj[key]) {
                    const found = find(obj[key], name, depth + 1);
                    if (found)
                        return found;
                }
            }
            return null;
        }

        function must(name) {
            const item = find(page, name);
            verify(item !== null, "nao achei " + name);
            return item;
        }

        function start(undoMs, conf) {
            host.reset();
            if (conf !== undefined)
                host.writeConf(conf);
            backend = host.makeBackend(undoMs === undefined ? 5000 : undoMs);
            page = createTemporaryObject(pageComponent, root, {backend: backend});
            tryVerify(function () { return backend.loaded; });
            // Controles seguem o estado lido.
            tryVerify(function () { return !backend.busy; });
        }

        function conf(theme, blur, accent, strength, auto3d) {
            return "THEME=" + theme + "\nBLUR=" + blur + "\nACCENT=" + accent + "\nBLUR_STRENGTH=" + strength + "\n"
                + (auto3d ? "AUTO_BLUR_DISABLED=true\n" : "");
        }

        function dialog() {
            return must("keepRevertDialog");
        }

        function test_themeCardsShowActiveTheme() {
            start();
            const light = must("lightCard");
            const dark = must("darkCard");
            verify(dark.checked);
            verify(!light.checked);
            compare(light.accessibleName, "Light");
            compare(dark.accessibleName, "Dark");
            // Previa com as cores de design/tokens.json de cada tema.
            verify(Qt.colorEqual(find(light, "preview").color, "#F4F6FA"));
            verify(Qt.colorEqual(find(dark, "preview").color, "#14161C"));
            verify(!dialog().visible);
        }

        function test_clickingLightCardAppliesAndOpensDialog() {
            start();
            must("lightCard").click();
            tryVerify(function () { return backend.dark === false; });
            tryVerify(function () { return dialog().visible; });
            verify(must("lightCard").checked);
            verify(!must("darkCard").checked);
            compare(host.calls()[host.calls().length - 1], "light");
            verify(find(dialog(), "countdown").text.indexOf("second") >= 0);
            verify(find(dialog(), "keepButton").text === "Keep");
            verify(find(dialog(), "revertButton").text === "Revert");
        }

        function test_countdownTextUsesTheSingleTenSecondConstant() {
            start(host.defaultUndoMs());
            compare(host.defaultUndoMs(), 10000);
            must("lightCard").click();
            tryVerify(function () { return dialog().visible && !backend.busy; });
            // Texto e contagem saem da mesma janela de 10 s (plural em ingles de origem).
            compare(backend.undoSecondsLeft, 10);
            compare(find(dialog(), "countdown").text, "The previous settings return in 10 seconds if you do not choose.");
            find(dialog(), "keepButton").click();
        }

        function test_countdownTextSingular() {
            start(1500);
            must("lightCard").click();
            // Apos o primeiro segundo faltam 500 ms: arredonda para 1 segundo.
            tryVerify(function () { return backend.undoSecondsLeft === 1; }, 1400);
            tryVerify(function () { return find(dialog(), "countdown").text.indexOf("1 second ") >= 0; }, 400);
            compare(find(dialog(), "countdown").text, "The previous settings return in 1 second if you do not choose.");
            find(dialog(), "keepButton").click();
        }

        function test_keepConfirmsChange() {
            start();
            must("lightCard").click();
            tryVerify(function () { return dialog().visible && !backend.busy; });
            find(dialog(), "keepButton").click();
            tryVerify(function () { return !dialog().visible; });
            verify(!backend.undoAvailable);
            verify(!backend.dark);
            wait(400);
            verify(!backend.dark);
        }

        function test_revertButtonRestoresEverything() {
            start();
            must("lightCard").click();
            tryVerify(function () { return dialog().visible && !backend.busy; });
            must("accent-pink").click();
            tryVerify(function () { return backend.accent === "pink" && !backend.busy; });
            find(dialog(), "revertButton").click();
            tryVerify(function () { return backend.dark === true && backend.accent === "blue" && !backend.busy; });
            tryVerify(function () { return !dialog().visible; });
            compare(host.calls().slice(-2), ["dark", "accent blue"]);
        }

        function test_noChoiceRevertsAfterTimeout() {
            // A janela de 10 s do KCM vira 400 ms aqui; o caminho do codigo e o mesmo.
            start(400);
            must("lightCard").click();
            tryVerify(function () { return backend.dark === false; });
            tryVerify(function () { return dialog().visible; });
            tryVerify(function () { return backend.dark === true && !backend.busy; }, 5000);
            tryVerify(function () { return !dialog().visible; });
            verify(must("darkCard").checked);
        }

        function test_blurSliderHasThreeMarksAndSnaps() {
            start();
            const slider = must("blurSlider");
            compare(slider.from, 0);
            compare(slider.to, 2);
            compare(slider.stepSize, 1);
            compare(slider.value, 1);
            compare(must("blurMark0").text, "Soft");
            compare(must("blurMark1").text, "Default");
            compare(must("blurMark2").text, "Intense");
            slider.value = 2;
            slider.moved();
            tryVerify(function () { return backend.blurStrength === 12; });
            slider.value = 0;
            slider.moved();
            tryVerify(function () { return backend.blurStrength === 4 && !backend.busy; });
            for (const call of host.calls()) {
                if (call.indexOf("blur-strength") === 0)
                    verify(["blur-strength 12", "blur-strength 4"].indexOf(call) >= 0, call);
            }
            tryVerify(function () { return dialog().visible; });
            find(dialog(), "revertButton").click();
            tryVerify(function () { return backend.blurStrength === 8 && !backend.busy; });
            tryVerify(function () { return slider.value === 1; });
        }

        function test_glassOffDisablesSlider() {
            start(5000, conf("dark", "off", "blue", 8, false));
            verify(must("glassSwitch").enabled);
            verify(!must("blurSlider").enabled);
            verify(!must("no3dMessage").visible);
        }

        function test_noThreeDDisablesGlassAndSlider() {
            start(5000, conf("dark", "off", "blue", 8, true));
            verify(must("no3dMessage").visible);
            verify(must("no3dMessage").text.indexOf("3D") >= 0);
            verify(!must("glassSwitch").enabled);
            verify(!must("glassSwitch").checked);
            verify(!must("blurSlider").enabled);
            must("glassSwitch").toggle();
            wait(200);
            verify(!backend.glass);
            compare(host.calls().filter(function (c) { return c.indexOf("blur") === 0; }).length, 0);
            // Tema e destaque seguem livres.
            verify(must("lightCard").enabled);
        }

        function test_accentCirclesNamesAndClick() {
            start();
            const names = ["blue", "violet", "pink", "green", "orange"];
            const labels = ["Blue", "Violet", "Pink", "Green", "Orange"];
            for (let i = 0; i < names.length; ++i) {
                const swatch = must("accent-" + names[i]);
                compare(swatch.accessibleName, labels[i]);
                compare(swatch.label, labels[i]);
            }
            verify(must("accent-blue").checked);
            verify(Qt.colorEqual(must("accent-blue").swatchColor, "#6C8EF5"));
            const violet = must("accent-violet");
            mouseMove(violet, violet.width / 2, violet.height / 2);
            tryVerify(function () { return violet.hovered; });
            violet.click();
            tryVerify(function () { return backend.accent === "violet"; });
            verify(violet.checked);
            tryVerify(function () { return dialog().visible; });
            compare(host.calls()[host.calls().length - 1], "accent violet");
        }

        function test_accentColorsFollowTheme() {
            start(5000, conf("light", "on", "blue", 8, false));
            verify(Qt.colorEqual(must("accent-blue").swatchColor, "#3F63D8"));
        }

        function test_cliErrorShowsMessageAndRetry() {
            host.reset();
            host.setEnv("FAKE_BAD_STATUS", "1");
            backend = host.makeBackend(5000);
            page = createTemporaryObject(pageComponent, root, {backend: backend});
            tryVerify(function () { return backend.error === "bad-status"; });
            verify(must("errorMessage").visible);
            verify(!must("lightCard").enabled);
        }
    }
}