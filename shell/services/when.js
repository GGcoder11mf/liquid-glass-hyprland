.pragma library
// "Lunch with Sam Friday at 1" → what, when, how often, where. Used by Spotlight and the Reminders widget, and by Calendar
// (apps/suite/qml/When.js is a link to this file).
//   parse(text, now, dayFirst) → { title, start, end, allDay, dated, timed, freq, interval, byDay, place, alarms, remind }
const DAYS = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"];
const MONTHS = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"];
const DAY = "(?:sun(?:day)?|mon(?:day)?|tue(?:s(?:day)?)?|wed(?:nesday)?|thu(?:rs?(?:day)?)?|fri(?:day)?|sat(?:urday)?)", FULL = "(?:sunday|monday|tuesday|wednesday|thursday|friday|saturday)";
const MON = "(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)";
const NUM = { a: 1, an: 1, one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10, other: 2, half: 0.5 }, N = "(\\d+(?:\\.\\d+)?|a|an|one|two|three|four|five|six|seven|eight|nine|ten)";
const T = "(\\d{1,2})(?:[:.](\\d{2}))?\\s*([ap])?\\.?m?\\.?(?![\\w/:]|[.:-]\\d)", DASH = "\\s*(?:-|–|—|to|till|until)\\s*";
function parse(text, now, dayFirst) {
    now = now || new Date(); if (dayFirst === undefined) dayFirst = true;
    let s = " " + text.trim().replace(/\s+/g, " ") + " ";
    const r = { title: "", start: null, end: null, allDay: false, dated: false, timed: false, freq: "", interval: 1, byDay: [], place: "", alarms: null, remind: false };
    const num = t => t in NUM ? NUM[t] : Number(t), at = (y, m, d) => new Date(y, m, d), today = at(now.getFullYear(), now.getMonth(), now.getDate());
    const plus = (d, n) => at(d.getFullYear(), d.getMonth(), d.getDate() + n), wd = t => DAYS.findIndex(d => d.startsWith(t.slice(0, 3).toLowerCase())), mo = t => MONTHS.findIndex(d => d.startsWith(t.slice(0, 3).toLowerCase()));
    // take the first match out of the sentence; `f` may refuse it by returning false
    const take = (re, f) => { const m = s.match(new RegExp("([\\s,(])" + re + "(?=[\\s,.;!?)])", "i")); if (!m) return false; const g = m.slice(2).map(x => x === undefined ? undefined : x.toLowerCase()); if (f(g, m) === false) return false; s = s.slice(0, m.index) + m[1] + "\u0001" + s.slice(m.index + m[0].length); return true; };
    let day = null, last = null, a = -1, b = -1, len = 0, days = 0, moment = null, part = -1;
    const valid = (y, m, d) => { const x = at(y, m, d); return x.getMonth() === m && x.getDate() === d ? x : null; };
    const nth = n => { for (let i = 0; i < 3; i++) { const f = at(now.getFullYear(), now.getMonth() + i, 1), x = valid(f.getFullYear(), f.getMonth(), n); if (x && x >= today) return x; } return null; };
    const dated = (d, m, y) => { if (m < 0 || m > 11) return null; if (y !== undefined && y !== null) return valid(y < 100 ? 2000 + y : y, m, d); const x = valid(now.getFullYear(), m, d); return x && x < today ? valid(now.getFullYear() + 1, m, d) : x || valid(now.getFullYear() + 1, m, d); };

    if (/^\s*(?:remind me|remember)\s+(?:to\s+)?/i.test(s)) { r.remind = true; s = s.replace(/^\s*(?:remind me|remember)\s+(?:to\s+)?/i, " "); }
    take("(?:remind(?: me)?|alert|alarm|notify me)\\s+" + N + "\\s*(min(?:ute)?s?|h(?:ou)?rs?|h|days?|weeks?)\\s+(?:before|earlier)", g => { r.alarms = [Math.round(num(g[0]) * (g[1][0] === "m" ? 1 : g[1][0] === "h" ? 60 : g[1][0] === "d" ? 1440 : 10080))]; });

    // how often
    const every = (f, i) => { r.freq = f; r.interval = i; };
    take("(?:every|each)\\s+(?:weekday|working day|work day)s?", () => { every("weekly", 1); r.byDay = [1, 2, 3, 4, 5]; }) ||
    take("(?:every|each)\\s+(" + DAY + "s?(?:(?:\\s*,\\s*|\\s+and\\s+|\\s*&\\s*)" + DAY + "s?)*)", g => { every("weekly", 1); r.byDay = g[0].split(/\s*,\s*|\s+and\s+|\s*&\s*/).map(x => wd(x) || 7).sort(); }) ||
    take("(?:every|each)\\s+(?:(other|\\d+|two|three|four|five|six)\\s+)?(day|week|month|year)s?", g => every({ day: "daily", week: "weekly", month: "monthly", year: "yearly" }[g[1]], g[0] ? num(g[0]) : 1)) ||
    take("(?:every|each)\\s+(morning|afternoon|evening|night)", g => { every("daily", 1); part = { morning: 9, afternoon: 15, evening: 19, night: 21 }[g[0]]; }) ||
    take("(daily|weekly|monthly|yearly|annually)", (g, m) => { if (s.slice(m.index + m[0].length).trim() && !/\d|\bat\b/.test(s.slice(m.index + m[0].length))) return false; every(g[0] === "annually" ? "yearly" : g[0], 1); });

    // from now on
    take("in\\s+(?:(half an hour)|" + N + "\\s*(min(?:ute)?s?|h(?:ou)?rs?|h|days?|weeks?|months?|years?))(?:\\s+time)?", g => {
        const n = g[0] ? 30 : num(g[1]), u = g[0] ? "min" : g[2];
        if (u.startsWith("mo")) day = at(today.getFullYear(), today.getMonth() + n, today.getDate()); else if (u[0] === "y") day = at(today.getFullYear() + n, today.getMonth(), today.getDate());
        else if (u[0] === "m" || u[0] === "h") moment = new Date(Math.ceil((+now + n * (u[0] === "m" ? 6e4 : 36e5)) / 6e4) * 6e4); else day = plus(today, n * (u[0] === "w" ? 7 : 1));
    });
    // the day: numbers first, then names
    const Y = "(?:,?\\s+(\\d{4}))?", ord = "(?:st|nd|rd|th)?", pre = "(?:on\\s+|from\\s+|the\\s+|by\\s+|(?:on|by) the\\s+)?", dy = "(?:" + DAY + ",?\\s+)?";
    day || moment || take(pre + "(\\d{4})-(\\d{1,2})-(\\d{1,2})", g => { day = valid(+g[0], g[1] - 1, +g[2]); return !!day; }) ||
    take(pre + dy + "(\\d{1,2})" + ord + DASH + "(\\d{1,2})" + ord + "\\s+(?:of\\s+)?(" + MON + ")" + Y, g => { day = dated(+g[0], mo(g[2]), g[3] && +g[3]); last = dated(+g[1], mo(g[2]), g[3] && +g[3]); return !!(day && last && last > day); }) ||
    take(pre + dy + "(" + MON + ")\\s+(\\d{1,2})" + ord + DASH + "(\\d{1,2})" + ord + Y, g => { day = dated(+g[1], mo(g[0]), g[3] && +g[3]); last = dated(+g[2], mo(g[0]), g[3] && +g[3]); return !!(day && last && last > day); }) ||
    take(pre + dy + "(\\d{1,2})" + ord + "\\s+(?:of\\s+)?(" + MON + ")" + Y, g => { day = dated(+g[0], mo(g[1]), g[2] && +g[2]); return !!day; }) ||
    take(pre + dy + "(" + MON + ")\\s+(?:the\\s+)?(\\d{1,2})" + ord + "(?!:|\\s*[ap]m)" + Y, g => { day = dated(+g[1], mo(g[0]), g[2] && +g[2]); return !!day; }) ||
    take(pre + "(\\d{1,2})/(\\d{1,2})(?:/(\\d{2,4}))?", g => { let d = +g[0], m = +g[1]; if ((!dayFirst || m > 12) && d <= 12) [d, m] = [m, d]; day = dated(d, m - 1, g[2] && +g[2]); return !!day; }) ||
    take("(?:the\\s+)?day after tomorrow", () => { day = plus(today, 2); }) || take(pre + "(today|tomorrow|tmrw|tmr)", g => { day = plus(today, g[0] === "today" ? 0 : 1); }) ||
    take("(tonight|this (?:morning|afternoon|evening))", g => { day = today; if (part < 0) part = g[0] === "tonight" ? 20 : { m: 9, a: 15, e: 19 }[g[0][5]]; }) ||
    take("next\\s+(week|month|year)", g => { day = g[0] === "week" ? plus(today, 7 - (today.getDay() + 6) % 7) : g[0] === "month" ? at(today.getFullYear(), today.getMonth() + 1, 1) : at(today.getFullYear() + 1, 0, 1); }) ||
    take("(?:on\\s+|this\\s+)?(?:this\\s+)?(?:the\\s+)?weekend", () => { day = plus(today, (6 - today.getDay() + 7) % 7); last = plus(day, 1); }) ||
    take("(?:from\\s+)?(" + FULL + ")" + DASH + "(" + FULL + ")", g => { day = plus(today, (wd(g[0]) - today.getDay() + 7) % 7); last = plus(day, (wd(g[1]) - wd(g[0]) + 7) % 7); }) ||
    take("(?:on\\s+|by\\s+|coming\\s+)?next\\s+(" + DAY + ")", g => { const mon = plus(today, 7 - (today.getDay() + 6) % 7); day = plus(mon, (wd(g[0]) + 6) % 7); }) ||
    take("(?:on|this|by|coming)\\s+(" + DAY + ")", g => { day = plus(today, (wd(g[0]) - today.getDay() + 7) % 7); day.week = 1; }) || take("(" + FULL + ")", g => { day = plus(today, (wd(g[0]) - today.getDay() + 7) % 7); day.week = 1; }) ||
    take("(tues?|wed|thurs?|fri|mon|sat|sun)", (g, m) => { const rest = s.slice(m.index + m[0].length).trim(); if (/^(sat|sun|mon|wed)$/.test(g[0]) && rest && !/^(at\b|from\b|\d|noon)/i.test(rest)) return false; day = plus(today, (wd(g[0]) - today.getDay() + 7) % 7); day.week = 1; }) ||
    take("(?:on|by)\\s+the\\s+(\\d{1,2})" + ord, g => { day = nth(+g[0]); return !!day; }) ||
    take("(?:the\\s+)?(\\d{1,2})(?:st|nd|rd|th)", (g, m) => { if (/^\s*[a-z]/i.test(s.slice(m.index + m[0].length)) && !/^\s*(?:at|from|for|with|in|on|every)\b/i.test(s.slice(m.index + m[0].length))) return false; day = nth(+g[0]); return !!day; });

    // the hour. Without am/pm: 1–7 is the afternoon, 8–12 as written; "in the evening" and such decide otherwise
    take("(?:in the|at)\\s+(morning|afternoon|evening|night)", g => { if (part < 0) part = { morning: 9, afternoon: 15, evening: 19, night: 21 }[g[0]]; }) || (day && take("(morning|afternoon|evening|night)", (g, m) => { const l = s.slice(0, m.index + 1); if (!l.endsWith("\u0001 ")) return false; if (part < 0) part = { morning: 9, afternoon: 15, evening: 19, night: 21 }[g[0]]; }));
    const mins = (h, m, p) => { h = +h; m = +(m || 0); if (h > 23 || m > 59 || (p && (h > 12 || h < 1))) return -1; if (p === "p" && h < 12) h += 12; else if (p === "a" && h === 12) h = 0; else if (!p && h >= 1 && h < 12 && (part >= 15 || (part < 0 && h < 8))) h += 12; return h * 60 + m; };
    moment || take("(?:from\\s+|between\\s+|at\\s+|@\\s*)?" + T.replace("(?![\\w/:]|[.:-]\\d)", "(?![\\w/:])") + "(?:" + DASH + "|\\s+and\\s+)" + T, (g, m) => {
        if (!g[2] && !g[5] && !g[1] && !g[4] && !/^.?(?:from|between|at|@)/i.test(m[0].slice(1).trim() ? m[0].trim() : "")) return false;
        let x = mins(g[0], g[1], g[2] || (g[5] && !(g[5] === "p" && +g[0] > +g[3] && +g[0] !== 12) ? g[5] : g[5] ? "a" : undefined)), y = mins(g[3], g[4], g[5] || undefined); if (x < 0 || y < 0) return false;
        if (y <= x && !g[5] && y + 720 > x && y < 720) y += 720; if (y <= x) y += 1440; a = x; b = y; }) ||
    take("(?:at\\s+|@\\s*|by\\s+)?(noon|midday|midnight)", g => { a = g[0] === "midnight" ? 1440 : 720; }) || take("(?:at\\s+|@\\s*|by\\s+|from\\s+)" + T + "(?:\\s*o['’]?clock)?", g => { a = mins(g[0], g[1], g[2]); return a >= 0; }) ||
    take("(\\d{1,2})(?:[:.](\\d{2}))?\\s*([ap])\\.?m\\.?", g => { a = mins(g[0], g[1], g[2]); return a >= 0; }) || take("(\\d{1,2}):(\\d{2})", g => { a = +g[0] > 0 && g[0].length === 1 ? mins(g[0], g[1]) : mins(g[0], g[1]) < 0 ? -1 : +g[0] * 60 + +g[1]; return a >= 0; });
    take("for\\s+(?:(half an hour|an hour and a half)|" + N + "\\s*(min(?:ute)?s?|h(?:ou)?rs?|h|days?|nights?|weeks?)(?:\\s+(?:and\\s+)?(\\d+)\\s*m(?:in(?:ute)?s?)?)?)", g => { if (g[0]) len = g[0][0] === "h" ? 30 : 90; else if (/^[dnw]/.test(g[2])) days = num(g[1]) * (g[2][0] === "w" ? 7 : 1); else len = Math.round(num(g[1]) * (g[2][0] === "m" ? 1 : 60)) + +(g[3] || 0); });

    // put together
    r.dated = !!(day || moment || r.freq); r.timed = a >= 0 || !!moment || part >= 0;
    if (!r.dated && !r.timed) { r.title = tidy(s); if (r.remind) return r; r.title = text.trim(); return r; }
    if (a < 0 && part >= 0) a = part * 60;
    if (moment) { r.start = moment; r.end = new Date(+moment + (len || 60) * 6e4); }
    else {
        if (!day) { day = today; if (r.byDay.length) while (!r.byDay.includes(day.getDay() || 7)) day = plus(day, 1); if (a >= 0 && +day === +today && a <= now.getHours() * 60 + now.getMinutes()) { day = plus(day, 1); if (r.byDay.length) while (!r.byDay.includes(day.getDay() || 7)) day = plus(day, 1); } }
        else if (day.week && +day === +today && (a >= 0 ? a <= now.getHours() * 60 + now.getMinutes() : false)) day = plus(day, 7);
        const m = (d, n) => new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, n);
        if (a >= 0) { r.start = m(day, a); r.end = b >= 0 ? m(last || day, b) : last ? m(last, a + (len || 60)) : m(day, a + (len || 60)); }
        else { r.allDay = true; r.start = day; r.end = plus(last || plus(day, Math.max(1, Math.round(days || 1)) - 1), 1); }
    }
    // where: "at Luigi's", "@ the office" – what is left behind an "at"
    const p = s.match(/\s(?:at|@)\s+((?:the\s+|my\s+)?[^\u0001,]{2,40}?)\s*(?=[\u0001,]|\s*$)/i);
    if (p && !r.remind && s.slice(0, p.index).replace(/[\u0001\s]/g, "")) { r.place = p[1].trim(); s = s.slice(0, p.index) + " " + s.slice(p.index + p[0].length); }
    r.title = tidy(s); return r;
}
function tidy(s) { return s.replace(/\u0001/g, " ").replace(/\s+/g, " ").replace(/\s+([,.;!?])/g, "$1").replace(/^[\s,;.–-]+|[\s,;–-]+$/g, "").replace(/\s+(?:on|at|from|by|and|,)$/i, "").replace(/^(?:on|at|and)\s+(?=\S)/i, "").trim(); }
function up(t) { return t ? t[0].toUpperCase() + t.slice(1) : t; }
// "Fri 25 Dec, 1:00 – 2:00 PM"
function tell(r, h24, point) {
    if (!r.start) return "";
    const D = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"], M = MONTHS.map(m => up(m.slice(0, 3))), now = new Date(), z = n => String(n).padStart(2, "0"), same = (a, b) => a.toDateString() === b.toDateString();
    const d = x => same(x, now) ? "Today" : same(x, new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1)) ? "Tomorrow" : D[x.getDay()] + " " + x.getDate() + " " + M[x.getMonth()] + (x.getFullYear() !== now.getFullYear() && Math.abs(x - now) > 2e10 ? " " + x.getFullYear() : "");
    const t = x => h24 ? z(x.getHours()) + ":" + z(x.getMinutes()) : (x.getHours() % 12 || 12) + ":" + z(x.getMinutes()) + (x.getHours() < 12 ? " AM" : " PM");
    const rep = !r.freq ? "" : r.byDay.length ? (r.byDay.join("") === "12345" ? "every weekday" : "every " + r.byDay.map(x => D[x % 7]).join(", ")) : r.interval > 1 ? "every " + r.interval + " " + { daily: "days", weekly: "weeks", monthly: "months", yearly: "years" }[r.freq] : "every " + { daily: "day", weekly: "week", monthly: "month", yearly: "year" }[r.freq];
    let o = d(r.start);
    if (r.allDay) { const e = new Date(r.end.getFullYear(), r.end.getMonth(), r.end.getDate() - 1); if (!point && !same(e, r.start)) o += " – " + d(e); }
    else o += ", " + t(r.start) + (point ? "" : same(r.start, r.end) ? " – " + t(r.end) : " – " + d(r.end) + ", " + t(r.end));
    return o + (rep ? ", " + rep : "") + (r.place ? " · " + r.place : "");
}
