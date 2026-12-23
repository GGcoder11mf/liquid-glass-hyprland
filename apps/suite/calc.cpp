#include "calc.h"
#include <QStringList>
#include <cmath>
#include <limits>
namespace {
constexpr long double PI = 3.141592653589793238462643383279502884L, E = 2.718281828459045235360287471352662498L;
struct Err { QString m; };
struct P {
    QString s; int i = 0; const Calc::Options& o; int depth = 0;
    void ws() { while (i < s.size() && (s[i].isSpace())) i++; }
    QChar peek() { ws(); return i < s.size() ? s[i] : QChar(0); }
    bool eat(QChar c) { if (peek() == c) { i++; return true; } return false; }
    bool eatWord(const char* w) {
        ws(); const QLatin1String l(w);
        if (QStringView(s).mid(i, l.size()).compare(l, Qt::CaseInsensitive) != 0) return false;
        if (i + l.size() < s.size() && s[i + l.size()].isLetter()) return false;
        i += l.size(); return true;
    }
    struct V { long double v; bool pct = false; };
    long double chk(long double v) { if (std::isnan(v)) throw Err{"Not a number"}; if (std::isinf(v)) throw Err{"Too large"}; return v; }
    long double expr() {
        if (++depth > 200) throw Err{"Too complex"};
        V a = term();
        long double x = a.v;
        for (;;) {
            const QChar c = peek();
            if (c != '+' && c != '-') break;
            i++;
            const V b = term();
            const long double y = b.pct ? x * b.v : b.v;             // 200 + 10% → 220
            x = chk(c == '+' ? x + y : x - y);
        }
        depth--;
        return x;
    }
    bool startsPrimary() { const QChar c = peek(); return c.isLetter() || c == '(' || c == QChar(0x221A) || c == QChar(0x221B) || c.isDigit() || c == '.'; }
    V term() {
        V a = unary();
        for (;;) {
            const QChar c = peek();
            if (c == '*' || c == '/') {
                i++;
                const V b = unary();
                if (c == '/' && b.v == 0) throw Err{"Can’t divide by 0"};
                a = {chk(c == '*' ? a.v * b.v : a.v / b.v), false};
            } else if (eatWord("mod")) {
                const V b = unary();
                if (b.v == 0) throw Err{"Can’t divide by 0"};
                a = {a.v - b.v * std::floor(a.v / b.v), false};
            } else if (startsPrimary()) a = {chk(a.v * unary().v), false};    // 2π, 3(4+1)
            else return a;
        }
    }
    V unary() {
        if (++depth > 200) throw Err{"Too complex"};
        V r;
        if (eat('-')) { r = unary(); r.v = -r.v; }
        else if (eat('+')) r = unary();
        else r = power();
        depth--;
        return r;
    }
    V power() {
        const V b = postfix();
        if (!eat('^')) return b;
        const V e = unary();
        if (b.v == 0 && e.v < 0) throw Err{"Can’t divide by 0"};
        // odd roots of negative numbers: (-8)^(1/3) = -2
        if (b.v < 0 && e.v != std::floor(e.v)) {
            const long double n = 1 / e.v, r = std::round(n);
            if (std::fabs(n - r) < 1e-12L && std::fmod(std::fabs(r), 2.0L) == 1) return {-std::pow(-b.v, e.v)};
        }
        return {chk(std::pow(b.v, e.v))};
    }
    V postfix() {
        V a{primary()};
        for (;;) {
            const QChar c = peek();
            if (c == '!') {
                i++;
                if (a.v < 0 || a.v != std::floor(a.v)) { if (a.v < 0 && a.v == std::floor(a.v)) throw Err{"Not defined"}; a.v = chk(std::tgamma(a.v + 1)); }
                else { if (a.v > 1754) throw Err{"Too large"}; long double r = 1; for (int k = 2; k <= int(a.v); k++) r *= k; a.v = r; }
                a.pct = false;
            } else if (c == '%') { i++; a.v /= 100; a.pct = true; }
            else if (c == QChar(0xB2)) { i++; a = {chk(a.v * a.v)}; }
            else if (c == QChar(0xB3)) { i++; a = {chk(a.v * a.v * a.v)}; }
            else return a;
        }
    }
    long double number() {
        const int b = i;
        while (i < s.size() && s[i].isDigit()) i++;
        if (i < s.size() && s[i] == '.') { i++; while (i < s.size() && s[i].isDigit()) i++; }
        if (i < s.size() && (s[i] == 'e' || s[i] == 'E')) {
            int k = i + 1;
            if (k < s.size() && (s[k] == '+' || s[k] == '-')) k++;
            if (k < s.size() && s[k].isDigit()) { while (k < s.size() && s[k].isDigit()) k++; i = k; }
        }
        const QByteArray t = s.mid(b, i - b).toLatin1();
        if (t == ".") throw Err{"Incomplete"};
        return chk(std::strtold(t.constData(), nullptr));
    }
    long double arg() { // f(x) or f x
        if (eat('(')) { const long double v = expr(); if (!eat(')') && peek() != QChar(0)) throw Err{"Missing )"}; return v; }
        if (eat('-')) return -power().v;
        return power().v;
    }
    long double rad(long double v) const { return o.degrees ? v * PI / 180 : v; }
    long double ang(long double v) const { return o.degrees ? v * 180 / PI : v; }
    static long double clean(long double v) { return std::fabs(v) < 1e-18L ? 0 : v; }
    long double primary() {
        const QChar c = peek();
        if (c == QChar(0)) throw Err{"Incomplete"};
        if (c.isDigit() || c == '.') return number();
        if (eat('(')) { const long double v = expr(); if (!eat(')') && peek() != QChar(0)) throw Err{"Missing )"}; return v; }
        if (eat(QChar(0x221A))) { const long double v = arg(); if (v < 0) throw Err{"Not a real number"}; return std::sqrt(v); }
        if (eat(QChar(0x221B))) return std::cbrt(arg());
        if (c == QChar(0x3C0)) { i++; return PI; }
        if (!c.isLetter()) throw Err{QString("Unexpected “%1”").arg(c)};
        const int b = i;
        while (i < s.size() && (s[i].isLetter() || (i > b && s[i].isDigit()))) i++;
        const QString raw = s.mid(b, i - b), w = raw.toLower();
        if (o.vars.contains(raw)) return o.vars[raw];
        if (w == "pi") return PI;
        if (w == "e") return E;
        if (w == "phi") return (1 + std::sqrt(5.0L)) / 2;
        if (w == "ans") return o.ans;
        if (w == "rand") return std::rand() / (RAND_MAX + 1.0L);
        const bool inv = eat(QChar(0x207B)) && eat(QChar(0xB9));                          // sin⁻¹
        const auto trig = [&](QString f, long double v) -> long double {
            if (inv) f = "a" + f;
            if (f == "sin") return clean(std::sin(rad(v)));
            if (f == "cos") return clean(std::cos(rad(v)));
            if (f == "tan") { if (std::fabs(std::cos(rad(v))) < 1e-17L) throw Err{"Not defined"}; return clean(std::tan(rad(v))); }
            if (f == "asin" || f == "acos") { if (std::fabs(v) > 1) throw Err{"Not defined"}; return ang(f == "asin" ? std::asin(v) : std::acos(v)); }
            if (f == "atan") return ang(std::atan(v));
            if (f == "sinh") return std::sinh(v);
            if (f == "cosh") return std::cosh(v);
            if (f == "tanh") return std::tanh(v);
            if (f == "asinh") return std::asinh(v);
            if (f == "acosh") { if (v < 1) throw Err{"Not defined"}; return std::acosh(v); }
            if (f == "atanh") { if (std::fabs(v) >= 1) throw Err{"Not defined"}; return std::atanh(v); }
            throw Err{"Unknown function"};
        };
        static const QStringList fs{"sin", "cos", "tan", "asin", "acos", "atan", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh"};
        QString f = w.startsWith("arc") ? "a" + w.mid(3) : w;
        if (fs.contains(f)) return chk(trig(f, arg()));
        const auto pos = [&](long double v) { if (v <= 0) throw Err{"Not defined"}; return v; };
        if (w == "ln") return std::log(pos(arg()));
        if (w == "log" || w == "lg") return std::log10(pos(arg()));
        if (w == "log2" || w == "lb") return std::log2(pos(arg()));
        if (w == "exp") return chk(std::exp(arg()));
        if (w == "sqrt") { const long double v = arg(); if (v < 0) throw Err{"Not a real number"}; return std::sqrt(v); }
        if (w == "cbrt") return std::cbrt(arg());
        if (w == "abs") return std::fabs(arg());
        if (w == "floor") return std::floor(arg());
        if (w == "ceil") return std::ceil(arg());
        if (w == "round") return std::round(arg());
        i = b;
        throw Err{QString("Unknown “%1”").arg(raw)};
    }
};
QString norm(QString s) {
    s.replace(QChar(0xD7), '*').replace(QChar(0xB7), '*').replace(QChar(0xF7), '/').replace(QChar(0x2212), '-').replace(QChar(0x2013), '-').remove(QChar(0x2009)).remove(QChar(0x202F)).remove(QChar(0xA0));
    s.replace("**", "^").remove(',');           // only ever a thousands separator here
    return s;
}
}
Calc::Result Calc::eval(const QString& e, const Options& o) {
    P p{norm(e), 0, o};
    try {
        const long double v = p.expr();
        if (p.peek() != QChar(0)) throw Err{p.peek() == ')' ? QString("Missing (") : QString("Unexpected “%1”").arg(p.peek())};
        return {v, {}};
    } catch (const Err& x) { return {0, x.m}; }
}
QString Calc::format(long double v, int digits, bool group) {
    if (std::isnan(v) || std::isinf(v)) return "Error";
    if (v == 0) return "0";
    const long double a = std::fabs(v);
    char b[128];
    QString s;
    if (a >= 1e16L || a < 1e-7L) {
        snprintf(b, sizeof b, "%.*Le", qMin(digits, 12) - 1, v);
        s = b;
        QString m = s.section('e', 0, 0), x = s.section('e', 1);
        if (m.contains('.')) { while (m.endsWith('0')) m.chop(1); if (m.endsWith('.')) m.chop(1); }
        return m.replace('-', QChar(0x2212)) + "e" + QString::number(x.toInt()).replace('-', QChar(0x2212));
    }
    const int intDigits = a < 1 ? 1 : int(std::floor(std::log10(a))) + 1;
    snprintf(b, sizeof b, "%.*Lf", qBound(0, digits - intDigits + (a < 1 ? int(-std::floor(std::log10(a))) : 0), 22), v);
    s = b;
    if (s.contains('.')) { while (s.endsWith('0')) s.chop(1); if (s.endsWith('.')) s.chop(1); }
    if (s == "-0") return "0";
    if (group) {
        const bool neg = s.startsWith('-');
        QString ip = s.section('.', 0, 0).mid(neg), fp = s.section('.', 1);
        for (int k = ip.size() - 3; k > 0; k -= 3) ip.insert(k, ',');
        s = (neg ? "-" : "") + ip + (fp.isEmpty() ? "" : "." + fp);
    }
    return s.replace('-', QChar(0x2212));
}

// ── programmer ──  precedence as in C: | ^ & << >> + - * / % ~ -
namespace {
struct Q {
    QString s; int i, base, bits; bool sg; quint64 ans; int depth = 0;
    quint64 mask() const { return bits == 64 ? ~0ULL : (1ULL << bits) - 1; }
    qint64  sx(quint64 v) const { v &= mask(); return bits == 64 ? qint64(v) : (v >> (bits - 1)) & 1 ? qint64(v | ~mask()) : qint64(v); }
    void ws() { while (i < s.size() && s[i].isSpace()) i++; }
    bool eat(const QString& t) { ws(); if (QStringView(s).mid(i, t.size()).compare(t, Qt::CaseInsensitive) != 0) return false; i += t.size(); return true; }
    bool word(const char* w) { ws(); const QString t(w); if (QStringView(s).mid(i, t.size()).compare(t, Qt::CaseInsensitive) != 0 || (i + t.size() < s.size() && s[i + t.size()].isLetterOrNumber())) return false; i += t.size(); return true; }
    quint64 lor() { quint64 a = lxor(); while (eat("|") || word("OR")) a |= lxor(); return a; }
    quint64 lxor() { quint64 a = land(); while (eat("^") || word("XOR")) a ^= land(); return a; }
    quint64 land() { quint64 a = shift(); for (;;) { if (word("NAND")) a = ~(a & shift()) & mask(); else if (word("NOR")) a = ~(a | shift()) & mask(); else if (eat("&") || word("AND")) a &= shift(); else return a; } }
    quint64 shift() {
        quint64 a = sum();
        for (;;) {
            if (eat("<<") || word("LSH")) { const quint64 n = sum(); a = n >= quint64(bits) ? 0 : (a << n) & mask(); }
            else if (eat(">>") || word("RSH")) { const quint64 n = sum(); a = n >= quint64(bits) ? (sg && sx(a) < 0 ? mask() : 0) : (sg ? quint64(sx(a) >> n) : (a & mask()) >> n) & mask(); }
            else if (word("ROL")) { const int n = int(sum() % bits); a = n ? ((a << n) | ((a & mask()) >> (bits - n))) & mask() : a; }
            else if (word("ROR")) { const int n = int(sum() % bits); a = n ? (((a & mask()) >> n) | (a << (bits - n))) & mask() : a; }
            else return a;
        }
    }
    quint64 sum() { quint64 a = mul(); for (;;) { if (eat("+")) a = (a + mul()) & mask(); else if (eat("-")) a = (a - mul()) & mask(); else return a; } }
    quint64 mul() {
        quint64 a = un();
        for (;;) {
            const bool m = eat("*"), d = !m && eat("/"), r = !m && !d && (eat("%") || word("MOD"));
            if (!m && !d && !r) return a;
            const quint64 b = un();
            if (m) { a = (a * b) & mask(); continue; }
            if ((b & mask()) == 0) throw Err{"Can’t divide by 0"};
            if (sg) { const qint64 x = sx(a), y = sx(b); a = quint64(y == -1 ? (d ? qint64(0 - quint64(x)) : 0) : d ? x / y : x % y) & mask(); }
            else a = d ? (a & mask()) / (b & mask()) : (a & mask()) % (b & mask());
        }
    }
    quint64 un() {
        if (++depth > 200) throw Err{"Too complex"};
        quint64 r;
        if (eat("-")) r = (0 - un()) & mask();
        else if (eat("+")) r = un();
        else if (eat("~") || word("NOT")) r = ~un() & mask();
        else r = prim();
        depth--;
        return r;
    }
    quint64 prim() {
        ws();
        if (i >= s.size()) throw Err{"Incomplete"};
        if (eat("(")) { const quint64 v = lor(); ws(); if (i < s.size() && !eat(")")) throw Err{"Missing )"}; return v; }
        if (word("ANS")) return ans & mask();
        int b = base;
        if (eat("0x")) b = 16; else if (eat("0b")) b = 2; else if (eat("0o")) b = 8;
        const int st = i;
        quint64 v = 0;
        while (i < s.size()) {
            const int d = s[i].isDigit() ? s[i].digitValue() : s[i].toLower() >= 'a' && s[i].toLower() <= 'f' && b == 16 ? s[i].toLower().unicode() - 'a' + 10 : 99;
            if (s[i] == '_' ) { i++; continue; }
            if (d >= b) break;
            if (v > (mask() - d) / b) throw Err{QString("Too large for %1 bits").arg(bits)};
            v = v * b + d; i++;
        }
        if (i == st) throw Err{QString("Unexpected “%1”").arg(s[i])};
        return v;
    }
};
}
Calc::IResult Calc::ieval(const QString& e, int base, int bits, bool sg, quint64 ans) {
    Q q{norm(e).remove(','), 0, base, bits, sg, ans};
    try {
        const quint64 v = q.lor() & q.mask();
        q.ws();
        if (q.i < q.s.size()) throw Err{QString("Unexpected “%1”").arg(q.s[q.i])};
        return {v, {}};
    } catch (const Err& x) { return {0, x.m}; }
}
QString Calc::iformat(quint64 v, int base, int bits, bool sg, bool group) {
    Q q{{}, 0, base, bits, sg, 0};
    v &= q.mask();
    QString s;
    bool neg = false;
    if (base == 10 && sg) { const qint64 x = q.sx(v); neg = x < 0; s = QString::number(neg ? 0 - quint64(x) : quint64(x)); }
    else s = QString::number(v, base).toUpper();
    const int n = base == 10 ? 3 : base == 8 ? 3 : 4;
    if (group) for (int k = s.size() - n; k > 0; k -= n) s.insert(k, base == 10 ? ',' : ' ');
    return (neg ? QString(QChar(0x2212)) : QString()) + s;
}
