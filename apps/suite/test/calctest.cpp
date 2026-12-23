#include "../calc.h"
#include <cmath>
#include <cstdio>
int main() {
    int bad = 0, n = 0;
    const auto t = [&](const char* e, const char* want, bool deg = true) {
        n++; Calc::Options o; o.degrees = deg; o.ans = 7;
        const auto r = Calc::eval(QString::fromUtf8(e), o);
        const QString g = r.ok() ? Calc::format(r.v) : "!" + r.error;
        if (g != QString::fromUtf8(want)) { bad++; printf("FAIL %-22s got %s want %s\n", e, qPrintable(g), want); }
    };
    t("1+2*3", "7"); t("(1+2)*3", "9"); t("2^3^2", "512"); t("-2^2", "−4"); t("(-2)^2", "4"); t("2^-1", "0.5"); t("2*-3", "−6"); t("5--3", "8");
    t("0.1+0.2", "0.3"); t("1/3", "0.333333333333333"); t("10/4", "2.5"); t("1÷0", "!Can’t divide by 0"); t("6÷2(1+2)", "9"); t("2π", "6.28318530717959"); t("3(4)(5)", "60");
    t("200+10%", "220"); t("200-10%", "180"); t("200*10%", "20"); t("50%", "0.5"); t("5!", "120"); t("0!", "1"); t("3!^2", "36"); t("20!", "2.43290200818e18"); t("(-1)!", "!Not defined");
    t("sin(30)", "0.5"); t("cos 60", "0.5"); t("tan(90)", "!Not defined"); t("sin(pi)", "0", false); t("sin⁻¹(1)", "90"); t("asin(2)", "!Not defined"); t("atan(1)", "45"); t("sin(180)", "0"); t("cos(90)", "0");
    t("√16", "4"); t("√(9+16)", "5"); t("√-1", "!Not a real number"); t("sqrt(-1)", "!Not a real number"); t("∛27", "3"); t("(-8)^(1/3)", "−2"); t("ln(e)", "1"); t("log 1000", "3"); t("log2(8)", "3"); t("ln 0", "!Not defined");
    t("1e3", "1,000"); t("2e", "5.43656365691809"); t("1.5e-3*2", "0.003"); t("7 mod 3", "1"); t("-7 mod 3", "2"); t("ans*2", "14"); t("1234567.891", "1,234,567.891"); t("10^20", "1e20"); t("10^-9", "1e−9");
    t("4²+3³", "43"); t("2√9", "6"); t("(1+2", "3"); t("1+2)", "!Missing ("); t("1+", "!Incomplete"); t("", "!Incomplete"); t("foo(2)", "!Unknown “foo”"); t("5 $", "!Unexpected “$”"); t(".5+.5", "1"); t(".", "!Incomplete");
    t("9999999999999999", "9,999,999,999,999,999"); t("1−1", "0"); t("0.1+0.7", "0.8"); t("4.35*100", "435"); t("1.1*1.1", "1.21"); t("10^5000", "!Too large"); t("abs(-3)", "3"); t("cos(0)^2+sin(0)^2", "1"); t("0.000001", "0.000001"); t("1,000+1", "1,001");
    const auto it = [&](const char* e, int b, int bits, bool sg, int ob, const char* want) {
        n++; const auto r = Calc::ieval(QString::fromUtf8(e), b, bits, sg);
        const QString g = r.ok() ? Calc::iformat(r.v, ob, bits, sg) : "!" + r.error;
        if (g != QString::fromUtf8(want)) { bad++; printf("FAIL int %-18s got %s want %s\n", e, qPrintable(g), want); }
    };
    it("FF+1", 16, 32, true, 10, "256"); it("127+1", 10, 8, true, 10, "−128"); it("255+1", 10, 8, false, 10, "0"); it("~0", 10, 16, false, 16, "FFFF"); it("1<<4|1", 10, 32, true, 2, "1 0001"); it("6 AND 3", 10, 32, true, 10, "2");
    it("6 XOR 3", 10, 32, true, 10, "5"); it("-8>>1", 10, 32, true, 10, "−4"); it("-7/2", 10, 32, true, 10, "−3"); it("7 MOD 4", 10, 32, true, 10, "3"); it("1/0", 10, 32, true, 10, "!Can’t divide by 0"); it("300", 10, 8, true, 10, "!Too large for 8 bits");
    it("0xff & 0b1111", 10, 32, true, 10, "15"); it("9", 8, 32, true, 10, "!Unexpected “9”"); it("1 ROR 1", 10, 8, false, 10, "128"); it("5 NAND 3", 10, 8, false, 10, "254"); it("1<<64", 10, 64, false, 10, "0"); it("-9223372036854775808/-1", 10, 64, true, 10, "−9,223,372,036,854,775,808");
    printf("%d tests, %d failed\n", n, bad);
    return bad != 0;
}
