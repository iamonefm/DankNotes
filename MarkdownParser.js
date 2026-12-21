.pragma library

function renderMarkdownHtml(md, enableNorg) {
  if (!md) return "<span style='color:#7f849c;'>Пустая заметка...</span>";
  var isNorg = !!enableNorg;
  var fence = String.fromCharCode(96, 96, 96);
  var bs = String.fromCharCode(92);
  var st = String.fromCharCode(42);
  var lines = md.split("\n");
  var out = [];
  var inCode = false;

  var hrRe = new RegExp("^(-{3,}|" + bs + st + "{3,}|_{3,}|={3,})$");
  var numRe = new RegExp("^(" + bs + "d+)" + bs + "." + bs + "s+(.*)$");
  var norgHeaderRe = new RegExp("^(" + bs + st + "{1,4})" + bs + "s+(.*)$");
  var norgTodoRe = new RegExp("^(-+)" + bs + "s+" + bs + "[([ xX" + bs + "-!?])" + bs + "]" + bs + "s+(.*)$");
  var norgBulletRe = new RegExp("^(-{2,4})" + bs + "s+(.*)$");
  var norgNumRe = new RegExp("^(~{1,4})" + bs + "s+(.*)$");

  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    var rawTrimmed = line.trim();
    var isFenceStart = rawTrimmed.startsWith(fence) || (isNorg && rawTrimmed.startsWith("@code"));
    var isFenceEnd = rawTrimmed.startsWith(fence) || (isNorg && rawTrimmed === "@end");

    if (!inCode && isFenceStart) {
      inCode = true;
      out.push("<pre style='background:#1e2030;padding:8px;border-radius:6px;font-family:monospace;'>");
      continue;
    } else if (inCode && isFenceEnd) {
      inCode = false;
      out.push("</pre>");
      continue;
    }

    var esc = line
      .replace(new RegExp("&", "g"), "&amp;")
      .replace(new RegExp("<", "g"), "&lt;")
      .replace(new RegExp(">", "g"), "&gt;");

    if (inCode) {
      out.push(esc + "\n");
      continue;
    }

    var trimmed = esc.trim();
    var numMatch = trimmed.match(numRe);
    var norgHeaderMatch = isNorg ? esc.match(norgHeaderRe) : null;
    var norgTodoMatch = isNorg ? trimmed.match(norgTodoRe) : null;
    var norgBulletMatch = isNorg ? trimmed.match(norgBulletRe) : null;
    var norgNumMatch = isNorg ? trimmed.match(norgNumRe) : null;

    if (hrRe.test(trimmed)) {
      out.push("<hr/>");
    } else if (esc.startsWith("### ") || (norgHeaderMatch && norgHeaderMatch[1].length >= 3)) {
      var h3Text = esc.startsWith("### ") ? esc.slice(4) : norgHeaderMatch[2];
      out.push("<h3>" + formatInline(h3Text, isNorg) + "</h3>");
    } else if (esc.startsWith("## ") || (norgHeaderMatch && norgHeaderMatch[1].length === 2)) {
      var h2Text = esc.startsWith("## ") ? esc.slice(3) : norgHeaderMatch[2];
      out.push("<h2>" + formatInline(h2Text, isNorg) + "</h2>");
    } else if (esc.startsWith("# ") || (norgHeaderMatch && norgHeaderMatch[1].length === 1)) {
      var h1Text = esc.startsWith("# ") ? esc.slice(2) : norgHeaderMatch[2];
      out.push("<h1>" + formatInline(h1Text, isNorg) + "</h1>");
    } else if (trimmed.startsWith("- [ ] ")) {
      out.push("<div>☐ " + formatInline(trimmed.slice(6), isNorg) + "</div>");
    } else if (trimmed.startsWith("- [x] ") || trimmed.startsWith("- [X] ")) {
      out.push("<div>☑ <s>" + formatInline(trimmed.slice(6), isNorg) + "</s></div>");
    } else if (norgTodoMatch) {
      var pad = norgTodoMatch[1].length * 10;
      var state = norgTodoMatch[2];
      var body = formatInline(norgTodoMatch[3], isNorg);
      if (state === "x" || state === "X") {
        out.push("<div style='margin-left:" + pad + "px;'>☑ <s>" + body + "</s></div>");
      } else if (state === "-") {
        out.push("<div style='margin-left:" + pad + "px;'>◐ " + body + "</div>");
      } else if (state === "!") {
        out.push("<div style='margin-left:" + pad + "px;'>⚠ <b>" + body + "</b></div>");
      } else if (state === "?") {
        out.push("<div style='margin-left:" + pad + "px;'>❓ " + body + "</div>");
      } else {
        out.push("<div style='margin-left:" + pad + "px;'>☐ " + body + "</div>");
      }
    } else if (norgBulletMatch) {
      var bPad = norgBulletMatch[1].length * 10;
      out.push("<div style='margin-left:" + bPad + "px;'>• " + formatInline(norgBulletMatch[2], isNorg) + "</div>");
    } else if (norgNumMatch) {
      var nPad = norgNumMatch[1].length * 10;
      out.push("<div style='margin-left:" + nPad + "px;'>▪ " + formatInline(norgNumMatch[2], isNorg) + "</div>");
    } else if (trimmed.startsWith("- ") || trimmed.startsWith("* ")) {
      out.push("<div>• " + formatInline(trimmed.slice(2), isNorg) + "</div>");
    } else if (numMatch) {
      out.push("<div>" + numMatch[1] + ". " + formatInline(numMatch[2], isNorg) + "</div>");
    } else if (trimmed.startsWith("&gt; ")) {
      out.push("<blockquote style='border-left:3px solid #7aa2f7;padding-left:8px;color:#a9b1d6;'>" + formatInline(trimmed.slice(5), isNorg) + "</blockquote>");
    } else if (trimmed === "") {
      out.push("<br/>");
    } else {
      out.push("<div>" + formatInline(esc, isNorg) + "</div>");
    }
  }
  if (inCode) out.push("</pre>");
  return out.join("");
}

function formatInline(s, enableNorg) {
  var bt = String.fromCharCode(96);
  var bs = String.fromCharCode(92);
  var st = String.fromCharCode(42);
  var est = bs + st;

  var codeRe = new RegExp(bt + "([^" + bt + "]+)" + bt, "g");
  var boldRe = new RegExp(est + est + "([^" + st + "]+)" + est + est, "g");
  var italicRe = new RegExp(est + "([^" + st + "]+)" + est, "g");
  var strikeRe = new RegExp("~~([^~]+)~~", "g");
  var urlCheckRe = new RegExp("^https?://", "i");

  s = s.replace(codeRe, "<code style='background:#1e2030;padding:1px 4px;border-radius:3px;font-family:monospace;'>$1</code>");
  s = s.replace(boldRe, "<b>$1</b>");

  if (enableNorg) {
    var norgBoldRe = new RegExp("(^|" + bs + "s)" + est + "([^" + st + bs + "n]+)" + est + "(?=$|" + bs + "s|[.,:;!?])", "g");
    var norgItalicRe = new RegExp("(^|" + bs + "s)/([^/" + bs + "n]+)/(?=$|" + bs + "s|[.,:;!?])", "g");
    var norgUnderRe = new RegExp("(^|" + bs + "s)_([^_" + bs + "n]+)_(?=$|" + bs + "s|[.,:;!?])", "g");
    var norgStrikeRe = new RegExp("(^|" + bs + "s)-([^-+" + bs + "n]+)-(?=$|" + bs + "s|[.,:;!?])", "g");
    var norgLinkRe = new RegExp(bs + "{:([^:}]+):" + bs + "}(?:" + bs + "[([^" + bs + "]]+)" + bs + "])?", "g");
    var norgExtRe = new RegExp(bs + "{(https?://[^}]+)" + bs + "}(?:" + bs + "[([^" + bs + "]]+)" + bs + "])?", "gi");
    var rootPrefixRe = new RegExp("^" + bs + "$/");

    s = s.replace(norgBoldRe, "$1<b>$2</b>");
    s = s.replace(norgItalicRe, "$1<i>$2</i>");
    s = s.replace(norgUnderRe, "$1<u>$2</u>");
    s = s.replace(norgStrikeRe, "$1<s>$2</s>");
    s = s.replace(norgLinkRe, function (m, rawTarget, label) {
      var target = rawTarget.replace(rootPrefixRe, "").trim();
      var text = (label && label.trim()) ? label.trim() : target;
      return "<a href='wiki://" + encodeURIComponent(target) + "' style='color:#bb9af7;text-decoration:none;'>" + text + "</a>";
    });
    s = s.replace(norgExtRe, function (m, url, label) {
      var text = (label && label.trim()) ? label.trim() : url;
      return "<a href='" + url + "' style='color:#7aa2f7;'>" + text + "</a>";
    });
  } else {
    s = s.replace(italicRe, "<i>$1</i>");
  }

  s = s.replace(strikeRe, "<s>$1</s>");

  var wikiRe = new RegExp(bs + "[" + bs + "[([^" + bs + "]]+)" + bs + "]" + bs + "]", "g");
  s = s.replace(wikiRe, function (m, inner) {
    var parts = inner.split("|");
    var target = parts[0].trim();
    var label = parts.length > 1 ? parts[1].trim() : target;
    if (urlCheckRe.test(target)) {
      return "<a href='" + target + "' style='color:#7aa2f7;'>" + label + "</a>";
    }
    return "<a href='wiki://" + encodeURIComponent(target) + "' style='color:#7aa2f7;text-decoration:none;'>" + label + "</a>";
  });

  var mdLinkRe = new RegExp(bs + "[([^" + bs + "]]+)" + bs + "]" + bs + "((https?://[^)" + bs + "s]+)" + bs + ")", "gi");
  var plainUrlRe = new RegExp("(^|[" + bs + "s(>])(https?://[^" + bs + "s<)\"']+)", "gi");
  s = s.replace(mdLinkRe, "<a href='$2' style='color:#7aa2f7;'>$1</a>");
  s = s.replace(plainUrlRe, "$1<a href='$2' style='color:#7aa2f7;'>$2</a>");
  return s;
}

