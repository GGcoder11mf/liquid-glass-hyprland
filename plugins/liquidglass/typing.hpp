// ── 9. putting text into the field that has the keyboard ──
// Every app tells the compositor (text-input-v3) which words stand around its cursor, so that input methods work. That is
// enough for text replacement ("omw" → "On my way!") and for the emoji picker. Nothing typed is recorded: the words before
// the cursor are only looked at when a space or a full stop follows. Password and other private fields are left alone.
#pragma once
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/managers/input/TextInput.hpp>
#include <hyprland/src/managers/input/InputMethodRelay.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>
#include <hyprland/src/protocols/TextInputV3.hpp>
#include <hyprland/src/devices/IKeyboard.hpp>
#include <hyprland/src/managers/SeatManager.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/ipc/s2/S2.hpp>
#include <xkbcommon/xkbcommon-keysyms.h>
#include <string>
#include <unordered_map>

namespace Typing {
    // CTextInput keeps its v3 object to itself; naming a private member in an explicit instantiation is allowed
    template <typename Tag, typename Tag::type M>
    struct SOpen { friend typename Tag::type reach(Tag) { return M; } };
    struct SV3 { using type = WP<CTextInputV3> CTextInput::*; friend type reach(SV3); };
    template struct SOpen<SV3, &CTextInput::m_v3Input>;

    struct SAll { using type = std::vector<UP<CTextInput>> CInputMethodRelay::*; friend type reach(SAll); };
    template struct SOpen<SAll, &CInputMethodRelay::m_textInputs>;

    // Hyprland tells apps "your text field has the keyboard" only while an input method runs. Without one, this does it.
    static WP<CWLSurfaceResource> g_focus;
    static void focus(SP<CWLSurfaceResource> s) {
        auto& relay = g_pInputManager->m_relay;
        if (!relay.m_inputMethod.expired()) return;
        g_focus = s;
        for (const auto& t : relay.*reach(SAll{})) {
            if (!t->isV3()) continue;
            if (t->focusedSurface() && t->focusedSurface() != s) t->leave();
            if (s && t->client() == s->client()) t->enter(s);
        }
    }
    static void bye() {
        auto& relay = g_pInputManager->m_relay;
        if (!relay.m_inputMethod.expired()) return;
        for (const auto& t : relay.*reach(SAll{})) if (t->isV3() && t->focusedSurface()) t->leave();
    }

    static std::unordered_map<std::string, std::string> g_words;
    static std::string                                  g_before;     // the field's text at the last key: unchanged means the app is still behind
    static bool                                         g_behind = false;

    static SP<CTextInputV3> field() {
        if (!g_pInputManager->m_relay.m_inputMethod.expired()) return nullptr;      // a real input method (Chinese, Japanese…) is in charge
        const auto t = g_pInputManager->m_relay.getFocusedTextInput();
        if (!t || !t->isV3() || !t->isEnabled()) return nullptr;
        return (t->*reach(SV3{})).lock();
    }
    static bool secret(const SP<CTextInputV3>& f) {
        const auto& c = f->m_current.contentType;
        return c.purpose == ZWP_TEXT_INPUT_V3_CONTENT_PURPOSE_PASSWORD || c.purpose == ZWP_TEXT_INPUT_V3_CONTENT_PURPOSE_PIN ||
            (c.hint & (ZWP_TEXT_INPUT_V3_CONTENT_HINT_HIDDEN_TEXT | ZWP_TEXT_INPUT_V3_CONTENT_HINT_SENSITIVE_DATA));
    }
    static bool insert(const std::string& text) {
        const auto f = field();
        if (!f || text.size() > 3500) return false;                                 // a Wayland message holds 4 kB
        f->commitString(text);
        f->sendDone();
        return true;
    }
    static bool ends(xkb_keysym_t s) {
        switch (s) {
            case XKB_KEY_space: case XKB_KEY_period: case XKB_KEY_comma: case XKB_KEY_exclam: case XKB_KEY_question: case XKB_KEY_semicolon: case XKB_KEY_colon:
            case XKB_KEY_parenright: return true;
            default: return false;
        }
    }
    static void key(const IKeyboard::SKeyEvent& e) {
        if (g_words.empty() || e.state != WL_KEYBOARD_KEY_STATE_PRESSED) return;
        const auto k = g_pSeatManager->m_keyboard.lock();
        const auto f = field();
        if (!k || !k->m_xkbState || !f || secret(f)) { g_before.clear(); return; }
        const auto sym = xkb_state_key_get_one_sym(k->m_xkbState, e.keycode + 8);
        if (sym >= XKB_KEY_Shift_L && sym <= XKB_KEY_Hyper_R) return;
        const auto& s = f->m_current.surrounding;
        g_behind      = !s.text.empty() && s.text == g_before;
        g_before      = s.text;
        if (g_behind || s.cursor != s.anchor || s.cursor > s.text.size() || (k->getModifiers() & ~(Input::HL_MODIFIER_SHIFT | Input::HL_MODIFIER_CAPS | Input::HL_MODIFIER_MOD2))) return;
        if (!ends(sym)) return;
        size_t from = s.cursor;
        while (from > 0 && !std::isspace(static_cast<unsigned char>(s.text[from - 1])) && s.cursor - from < 64) from--;
        std::string word = s.text.substr(from, s.cursor - from);
        auto        it   = g_words.find(word);
        while (it == g_words.end() && !word.empty() && std::string_view{"(\"'[{"}.contains(word[0])) { word.erase(0, 1); it = g_words.find(word); }
        if (it == g_words.end() || word.empty()) return;
        f->deleteSurroundingText(word.size(), 0);
        f->commitString(it->second);
        f->sendDone();                                                              // the key itself follows and lands behind it. (g_before stays: until the app
        // reports its new text, the old one must not be expanded a second time)
    }
    // "short\tlong\n…", with \\n and \\t inside
    static void set(const std::string& all) {
        g_words.clear();
        const auto plain = [](std::string s) {
            std::string o;
            for (size_t i = 0; i < s.size(); i++)
                if (s[i] == '\\' && i + 1 < s.size()) { const char c = s[++i]; o += c == 'n' ? '\n' : c == 't' ? '\t' : c; } else o += s[i];
            return o;
        };
        for (size_t at = 0; at < all.size();) {
            const auto nl = std::min(all.find('\n', at), all.size()), tab = all.find('\t', at);
            if (tab < nl && tab > at && nl - tab < 3500) g_words[plain(all.substr(at, tab - at))] = plain(all.substr(tab + 1, nl - tab - 1));
            at = nl + 1;
        }
    }
    // where the text cursor is, on the screen
    static bool caret(CBox& b) {
        const auto t = g_pInputManager->m_relay.getFocusedTextInput();
        const auto w = Desktop::focusState()->window();
        if (!t || !w || !t->isEnabled()) return false;
        b = t->cursorBox();
        if (b.height <= 0 || b.height > 200) return false;
        const auto o = w->geometricBox(Desktop::View::IGeometric::GEOMETRIC_CURRENT);
        b.x += o.x; b.y += o.y;
        return o.containsPoint(b.pos());
    }
}
