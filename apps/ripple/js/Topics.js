.pragma library
// What a site is about, for the sites everybody uses. Others are asked about by title (scripts/topics.py).
var sites = {
    "Coding": "github.com gitlab.com bitbucket.org codeberg.org sr.ht stackoverflow.com stackexchange.com superuser.com serverfault.com askubuntu.com npmjs.com pypi.org crates.io docs.rs rust-lang.org python.org go.dev nodejs.org developer.mozilla.org w3schools.com geeksforgeeks.org leetcode.com hackerrank.com codeforces.com replit.com codepen.io jsfiddle.net vercel.com netlify.com readthedocs.io cppreference.com qt.io archlinux.org hypr.land hyprland.org wiki.nixos.org kernel.org docker.com kubernetes.io localhost 127.0.0.1 dev.to css-tricks.com caniuse.com regex101.com godbolt.org freedesktop.org gnome.org kde.org ubuntu.com garudalinux.org debian.org",
    "Videos": "youtube.com youtu.be vimeo.com twitch.tv dailymotion.com nebula.tv odysee.com kick.com",
    "Films & TV": "netflix.com primevideo.com hotstar.com jiocinema.com disneyplus.com hulu.com max.com imdb.com letterboxd.com rottentomatoes.com themoviedb.org myanimelist.net anilist.co crunchyroll.com trakt.tv justwatch.com sonyliv.com zee5.com metacritic.com",
    "Shopping": "amazon.com amazon.in amazon.co.uk amazon.de flipkart.com ebay.com etsy.com aliexpress.com myntra.com ajio.com meesho.com walmart.com target.com bestbuy.com newegg.com ikea.com nykaa.com croma.com tatacliq.com mdcomputers.in vedantcomputers.com primeabgb.com temu.com shein.com zalando.com pcpartpicker.com olx.in blinkit.com bigbasket.com decathlon.in",
    "News": "news.google.com news.ycombinator.com bbc.com bbc.co.uk cnn.com nytimes.com theguardian.com reuters.com apnews.com washingtonpost.com aljazeera.com ndtv.com thehindu.com indianexpress.com hindustantimes.com timesofindia.indiatimes.com indiatoday.in scroll.in thewire.in livemint.com",
    "Social": "x.com twitter.com facebook.com instagram.com threads.net bsky.app mastodon.social tiktok.com pinterest.com linkedin.com tumblr.com snapchat.com",
    "Messages": "mail.google.com outlook.live.com outlook.office.com mail.yahoo.com mail.proton.me web.whatsapp.com web.telegram.org discord.com slack.com teams.microsoft.com messages.google.com zoom.us meet.google.com",
    "Work": "docs.google.com sheets.google.com slides.google.com drive.google.com calendar.google.com notion.so notion.com trello.com asana.com atlassian.net airtable.com linear.app monday.com office.com onedrive.live.com dropbox.com miro.com clickup.com evernote.com",
    "Music": "open.spotify.com spotify.com music.youtube.com soundcloud.com bandcamp.com genius.com last.fm music.apple.com jiosaavn.com gaana.com tidal.com ultimate-guitar.com azlyrics.com discogs.com",
    "Games": "store.steampowered.com steampowered.com steamcommunity.com epicgames.com gog.com itch.io ign.com gamespot.com polygon.com pcgamer.com kotaku.com nexusmods.com protondb.com fextralife.com chess.com lichess.org roblox.com minecraft.net curseforge.com modrinth.com speedrun.com playstation.com xbox.com nintendo.com",
    "AI": "claude.ai anthropic.com chatgpt.com openai.com gemini.google.com perplexity.ai huggingface.co midjourney.com civitai.com ollama.com copilot.microsoft.com aistudio.google.com notebooklm.google.com",
    "Travel": "booking.com airbnb.com airbnb.co.in tripadvisor.com tripadvisor.in expedia.com skyscanner.net kayak.com makemytrip.com goibibo.com irctc.co.in cleartrip.com ixigo.com maps.google.com openstreetmap.org uber.com agoda.com hostelworld.com redbus.in",
    "Food": "allrecipes.com seriouseats.com bbcgoodfood.com swiggy.com zomato.com foodnetwork.com bonappetit.com epicurious.com indianhealthyrecipes.com vegrecipesofindia.com ubereats.com doordash.com",
    "Money": "paypal.com wise.com onlinesbi.sbi hdfcbank.com icicibank.com axisbank.com zerodha.com groww.in tradingview.com moneycontrol.com investing.com finance.yahoo.com coinmarketcap.com coinbase.com binance.com screener.in bloomberg.com economictimes.indiatimes.com",
    "Sport": "espn.com espncricinfo.com cricbuzz.com fifa.com uefa.com nba.com skysports.com formula1.com goal.com flashscore.com iplt20.com",
    "Learning": "coursera.org udemy.com khanacademy.org edx.org duolingo.com brilliant.org nptel.ac.in byjus.com unacademy.com pw.live quizlet.com chegg.com brainly.in vedantu.com doubtnut.com ocw.mit.edu wolframalpha.com desmos.com",
    "Science": "wikipedia.org arxiv.org nature.com science.org sciencedirect.com pubmed.ncbi.nlm.nih.gov nasa.gov scholar.google.com researchgate.net newscientist.com quantamagazine.org britannica.com",
    "Jobs": "naukri.com indeed.com glassdoor.com glassdoor.co.in internshala.com wellfound.com upwork.com fiverr.com freelancer.com",
    "Design": "figma.com dribbble.com behance.net fonts.google.com fontawesome.com unsplash.com pexels.com canva.com coolors.co wallhaven.cc flaticon.com deviantart.com artstation.com mobbin.com",
    "Tech": "theverge.com arstechnica.com gsmarena.com techcrunch.com wired.com rtings.com notebookcheck.net tomshardware.com techpowerup.com macrumors.com 9to5mac.com engadget.com xda-developers.com videocardz.com nanoreview.net 91mobiles.com phoronix.com"
};
var colors = { "Coding": "green", "Videos": "red", "Films & TV": "purple", "Shopping": "orange", "News": "graphite", "Social": "pink", "Messages": "blue", "Work": "blue", "Music": "pink", "Games": "purple", "AI": "orange", "Travel": "yellow", "Food": "orange", "Money": "green", "Sport": "red", "Learning": "blue", "Science": "yellow", "Jobs": "graphite", "Design": "pink", "Tech": "graphite", "Health": "red", "Home": "yellow" };
var order = ["blue", "green", "orange", "purple", "red", "yellow", "pink", "graphite"];
var by = null;
function site(host) {                       // "docs.python.org" → docs.python.org, python.org
    if (!by) { by = {}; for (var t in sites) sites[t].split(" ").forEach(function (h) { by[h] = t; }); }
    for (var h = host.replace(/^www\./, ""); h; h = h.indexOf(".") > 0 ? h.slice(h.indexOf(".") + 1) : "") if (by[h]) return by[h];
    return "";
}
function color(topic, used) {
    var c = colors[topic]; if (c && used.indexOf(c) < 0) return c;
    return order.find(function (x) { return used.indexOf(x) < 0; }) || "";
}
// tabs: [{ key, topic, site, group }] in order; names: { colour: name }. → { groups: { colour: name }, put: [[key, colour]] }
function plan(tabs, names, least) {
    var put = [], g = {}, n = {}, k; for (k in names) if (tabs.some(function (t) { return t.group === k; })) g[k] = names[k];
    var used = []; tabs.forEach(function (t) { if (t.group && used.indexOf(t.group) < 0) used.push(t.group); });
    var free = tabs.filter(function (t) { return !t.group; });
    function gather(what, min) {
        var count = {}; free.forEach(function (t) { var w = t[what]; if (w) (count[w] = count[w] || []).push(t); });
        Object.keys(count).sort(function (a, b) { return count[b].length - count[a].length; }).forEach(function (w) {
            var c = Object.keys(g).find(function (x) { return g[x] === w; });
            if (!c) { if (count[w].length < min) return; c = color(w, used); if (!c) return; g[c] = w; used.push(c); }
            count[w].forEach(function (t) { put.push([t.key, c]); }); free = free.filter(function (t) { return count[w].indexOf(t) < 0; });
        });
    }
    gather("topic", least); gather("site", Math.max(3, least));      // several pages of one site belong together as well
    return { groups: g, put: put };
}
