.pragma library

function renderMarkdownHtml(md, enableNorg, palette) {
  var p = palette || {};
  var cCodeBg = p.codeBg || "transparent";
  var cPrimary = p.primary || "currentColor";
  var cSecondary = p.secondary || cPrimary;
  var cSuccess = p.success || cPrimary;
  var cWarning = p.warning || cPrimary;
  var cError = p.error || cPrimary;
  var mono = p.monoFont || "monospace";
  var cMuted = p.muted || "currentColor";

  var emptyLabel = p.emptyText || "Empty note...";

  if (!md) return "<span style='color:" + cMuted + ";'>" + emptyLabel + "</span>";
  var isNorg = !!enableNorg;
  var fence = String.fromCharCode(96, 96, 96);
  var bs = String.fromCharCode(92);
  var st = String.fromCharCode(42);
  var lines = md.split("\n");
  var out = [];
  var inCode = false;

  var hrRe = new RegExp("^(-{3,}|" + bs + st + "{3,}|_{3,}|={3,})$");
  var numRe = new RegExp("^(" + bs + "d+)" + bs + "." + bs + "s+(.*)$");
  var lb = String.fromCharCode(91);
  var rb = String.fromCharCode(93);
  var mdTodoRe = new RegExp("^(" + bs + "s*)-" + bs + "s+" + bs + lb + "(" + lb + " xX" + rb + ")" + bs + rb + bs + "s+(.*)$");

  var norgHeaderRe = new RegExp("^(" + bs + st + "{1,4})" + bs + "s+(.*)$");
  var norgTodoRe = new RegExp("^(-+)" + bs + "s+" + bs + "(([ xX" + bs + "-!?])" + bs + ")" + bs + "s+(.*)$");
  var norgStatusPrefixRe = new RegExp("^" + bs + "(([ xX" + bs + "-!?])" + bs + ")" + bs + "s+(.*)$");
  var norgBulletRe = new RegExp("^(-{2,4})" + bs + "s+(.*)$");
  var norgNumRe = new RegExp("^(~{1,4})" + bs + "s+(.*)$");

  function renderNorgTaskIcon(state, lineIdx) {
    if (state === "x" || state === "X")
      return "<a href='task://" + lineIdx + "' style='text-decoration:none;color:" + cSuccess + ";'>☑</a>";
    if (state === "-")
      return "<a href='task://" + lineIdx + "' style='text-decoration:none;color:" + cWarning + ";'>◐</a>";
    if (state === "!")
      return "<a href='task://" + lineIdx + "' style='text-decoration:none;color:" + cError + ";'>⚠</a>";
    if (state === "?")
      return "<a href='task://" + lineIdx + "' style='text-decoration:none;color:" + cSecondary + ";'>❓</a>";
    return "<a href='task://" + lineIdx + "' style='text-decoration:none;color:" + cPrimary + ";'>☐</a>";
  }

  function renderNorgHeader(tag, rawText, lineIdx) {
    var m = rawText.match(norgStatusPrefixRe);
    if (m) {
      var taskState = m[1];
      var body = formatInline(m[2], true, p);
      var icon = renderNorgTaskIcon(taskState, lineIdx);
      if (taskState === "x" || taskState === "X")
        return "<" + tag + ">" + icon + " <s>" + body + "</s></" + tag + ">";
      return "<" + tag + ">" + icon + " " + body + "</" + tag + ">";
    }
    return "<" + tag + ">" + formatInline(rawText, true, p) + "</" + tag + ">";
  }

  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    var rawTrimmed = line.trim();
    var isFenceStart = rawTrimmed.startsWith(fence) || (isNorg && rawTrimmed.startsWith("@code"));
    var isFenceEnd = rawTrimmed.startsWith(fence) || (isNorg && rawTrimmed === "@end");

    if (!inCode && isFenceStart) {
      inCode = true;
      out.push("<pre style='background:" + cCodeBg + ";padding:8px;border-radius:6px;font-family:" + mono + ";'>");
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
    var mdTodoMatch = esc.match(mdTodoRe);
    var norgHeaderMatch = isNorg ? esc.match(norgHeaderRe) : null;
    var norgTodoMatch = isNorg ? trimmed.match(norgTodoRe) : null;
    var norgBulletMatch = isNorg ? trimmed.match(norgBulletRe) : null;
    var norgNumMatch = isNorg ? trimmed.match(norgNumRe) : null;

    if (hrRe.test(trimmed)) {
      out.push("<hr/>");
    } else if (esc.startsWith("### ")) {
      out.push("<h3>" + formatInline(esc.slice(4), isNorg, p) + "</h3>");
    } else if (norgHeaderMatch && norgHeaderMatch[1].length >= 3) {
      out.push(renderNorgHeader("h3", norgHeaderMatch[2], i));
    } else if (esc.startsWith("## ")) {
      out.push("<h2>" + formatInline(esc.slice(3), isNorg, p) + "</h2>");
    } else if (norgHeaderMatch && norgHeaderMatch[1].length === 2) {
      out.push(renderNorgHeader("h2", norgHeaderMatch[2], i));
    } else if (esc.startsWith("# ")) {
      out.push("<h1>" + formatInline(esc.slice(2), isNorg, p) + "</h1>");
    } else if (norgHeaderMatch && norgHeaderMatch[1].length === 1) {
      out.push(renderNorgHeader("h1", norgHeaderMatch[2], i));
    } else if (mdTodoMatch) {
      var mdPad = mdTodoMatch[1].length * 8;
      var mdState = mdTodoMatch[2];
      var mdBody = formatInline(mdTodoMatch[3], isNorg, p);
      if (mdState === "x" || mdState === "X") {
        out.push("<div style='margin-left:" + mdPad + "px;'><a href='task://" + i + "' style='text-decoration:none;color:" + cSuccess + ";'>☑</a> <s>" + mdBody + "</s></div>");
      } else {
        out.push("<div style='margin-left:" + mdPad + "px;'><a href='task://" + i + "' style='text-decoration:none;color:" + cPrimary + ";'>☐</a> " + mdBody + "</div>");
      }
    } else if (norgTodoMatch) {
      var pad = norgTodoMatch[1].length * 10;
      var state = norgTodoMatch[2];
      var body = formatInline(norgTodoMatch[3], isNorg, p);
      var icon = renderNorgTaskIcon(state, i);
      if (state === "x" || state === "X") {
        out.push("<div style='margin-left:" + pad + "px;'>" + icon + " <s>" + body + "</s></div>");
      } else if (state === "!") {
        out.push("<div style='margin-left:" + pad + "px;'>" + icon + " <b>" + body + "</b></div>");
      } else {
        out.push("<div style='margin-left:" + pad + "px;'>" + icon + " " + body + "</div>");
      }
    } else if (norgBulletMatch) {
      var bPad = norgBulletMatch[1].length * 10;
      out.push("<div style='margin-left:" + bPad + "px;'>• " + formatInline(norgBulletMatch[2], isNorg, p) + "</div>");
    } else if (norgNumMatch) {
      var nPad = norgNumMatch[1].length * 10;
      out.push("<div style='margin-left:" + nPad + "px;'>▪ " + formatInline(norgNumMatch[2], isNorg, p) + "</div>");
    } else if (trimmed.startsWith("- ") || trimmed.startsWith("* ")) {
      out.push("<div>• " + formatInline(trimmed.slice(2), isNorg, p) + "</div>");
    } else if (numMatch) {
      out.push("<div>" + numMatch[1] + ". " + formatInline(numMatch[2], isNorg, p) + "</div>");
    } else if (trimmed.startsWith("&gt; ")) {
      out.push("<blockquote style='border-left:3px solid " + cPrimary + ";padding-left:8px;color:" + cMuted + ";'>" + formatInline(trimmed.slice(5), isNorg, p) + "</blockquote>");
    } else if (trimmed === "") {
      out.push("<br/>");
    } else {
      out.push("<div>" + formatInline(esc, isNorg, p) + "</div>");
    }
  }
  if (inCode) out.push("</pre>");
  return out.join("");
}



function formatInline(s, enableNorg, palette) {
  function decodeEntities(str) {
    return str.replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&");
  }


  function safeHref(escapedUrl) {
    return escapedUrl.replace(/'/g, "&#39;").replace(/"/g, "&quot;");
  }
  function encodeWikiTarget(escapedTarget) {
    return encodeURIComponent(decodeEntities(escapedTarget)).replace(/'/g, "%27");
  }




  var p = palette || {};
  var mono = p.monoFont || "monospace";
  var cCodeBg = p.codeBg || "transparent";
  var cPrimary = p.primary || "currentColor";
  var cSecondary = p.secondary || cPrimary;


  var bt = String.fromCharCode(96);
  var bs = String.fromCharCode(92);
  var st = String.fromCharCode(42);
  var est = bs + st;

  var codeRe = new RegExp(bt + "([^" + bt + "]+)" + bt, "g");
  var boldRe = new RegExp(est + est + "([^" + st + "]+)" + est + est, "g");
  var italicRe = new RegExp(est + "([^" + st + "]+)" + est, "g");
  var strikeRe = new RegExp("~~([^~]+)~~", "g");
  var urlCheckRe = new RegExp("^https?://", "i");

  s = s.replace(codeRe, "<code style='background:" + cCodeBg + ";padding:1px 4px;border-radius:3px;font-family:" + mono + ";'>$1</code>");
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
      return "<a href='wiki://" + encodeWikiTarget(target) + "' style='color:" + cSecondary + ";text-decoration:none;'>" + text + "</a>";
    });
    s = s.replace(norgExtRe, function (m, url, label) {
      var text = (label && label.trim()) ? label.trim() : url;
      return "<a href='" + safeHref(url) + "' style='color:" + cPrimary + ";'>" + text + "</a>";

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
      return "<a href='" + safeHref(target) + "' style='color:" + cPrimary + ";'>" + label + "</a>";
    }
    return "<a href='wiki://" + encodeWikiTarget(target) + "' style='color:" + cPrimary + ";text-decoration:none;'>" + label + "</a>";
  });


  var mdLinkRe = new RegExp(bs + "[([^" + bs + "]]+)" + bs + "]" + bs + "((https?://[^)" + bs + "s]+)" + bs + ")", "gi");
  var plainUrlRe = new RegExp("(^|[" + bs + "s(>])(https?://[^" + bs + "s<)" + String.fromCharCode(34) + "']+)", "gi");

  s = s.replace(mdLinkRe, function (m, text, url) {
    return "<a href='" + safeHref(url) + "' style='color:" + cPrimary + ";'>" + text + "</a>";
  });
  s = s.replace(plainUrlRe, function (m, prefix, url) {
    return prefix + "<a href='" + safeHref(url) + "' style='color:" + cPrimary + ";'>" + url + "</a>";
  });



  return s;
}
