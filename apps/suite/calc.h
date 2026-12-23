#pragma once
// Calculator core: a small recursive-descent parser. No Qt GUI, so it is unit-tested on its own (test/calctest.cpp).
//   expr    := term (('+'|'-') term)*           percent: 200 + 10 % = 220 (like a pocket calculator)
//   term    := unary (('×'|'÷'|'mod'|implicit) unary)*
//   unary   := ('+'|'-') unary | power
//   power   := postfix ('^' unary)?             right associative, so -2^2 = -4 and 2^3^2 = 512
//   postfix := primary ('!'|'%'|'²'|'³')*
#include <QHash>
#include <QString>
namespace Calc {
struct Result { long double v = 0; QString error; bool ok() const { return error.isEmpty(); } };
struct Options { bool degrees = true; long double ans = 0; QHash<QString, long double> vars; };
Result  eval(const QString& expr, const Options& o = {});
QString format(long double v, int digits = 15, bool group = true);

// programmer mode: two's complement integers of 8, 16, 32 or 64 bits
struct IResult { quint64 v = 0; QString error; bool ok() const { return error.isEmpty(); } };
IResult ieval(const QString& expr, int base, int bits, bool isSigned, quint64 ans = 0);
QString iformat(quint64 v, int base, int bits, bool isSigned, bool group = true);
}
