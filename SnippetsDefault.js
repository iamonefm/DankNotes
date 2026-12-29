.pragma library

var DEFAULT_SNIPPETS = [
  {
    trigger: "/date, @date, /дата, @дата",
    label: "Current date (YYYY-MM-DD)",
    template: "$DATE "
  },
  {
    trigger: "/time, @time, /время, @время",
    label: "Current time (HH:MM)",
    template: "$TIME "
  },
  {
    trigger: "/now, @now, /сейчас, @сейчас",
    label: "Date and time (YYYY-MM-DD HH:MM)",
    template: "$NOW "
  },
  {
    trigger: "/daily, @daily",
    label: "Daily note header",
    templates: {
      md: "# $DATE ($WEEKDAY)\n\n## Tasks\n- [ ] $CURSOR\n\n## Notes\n",
      norg: "* $DATE ($WEEKDAY)\n\n** Tasks\n- ( ) $CURSOR\n\n** Notes\n"
    }
  },
  {
    trigger: "/todo, @todo, /task",
    label: "Task item",
    templates: {
      md: "- [ ] $CURSOR",
      norg: "- ( ) $CURSOR"
    }
  },
  {
    trigger: "/done",
    label: "Completed task",
    templates: {
      md: "- [x] $CURSOR",
      norg: "- (x) $CURSOR"
    }
  },
  {
    trigger: "/hold",
    label: "Task on hold (Neorg)",
    templates: {
      norg: "- (?) $CURSOR"
    }
  },
  {
    trigger: "/urgent",
    label: "Urgent task (Neorg)",
    templates: {
      norg: "- (!) $CURSOR"
    }
  },
  {
    trigger: "/code",
    label: "Code block",
    templates: {
      md: "```\$CURSOR\n\n```",
      norg: "@code $CURSOR\n\n@end"
    }
  },
  {
    trigger: "/hr, /line",
    label: "Horizontal divider",
    templates: {
      md: "\n---\n$CURSOR",
      norg: "\n---\n$CURSOR"
    }
  },
  {
    trigger: "/quote",
    label: "Blockquote",
    templates: {
      md: "> $CURSOR",
      norg: "> $CURSOR"
    }
  },
  {
    trigger: "/callout, /note",
    label: "Note / Callout block",
    templates: {
      md: "> [!NOTE]\n> $CURSOR",
      norg: "= Note\n$CURSOR\n=end"
    }
  },
  {
    trigger: "/table",
    label: "2-column table (Markdown)",
    templates: {
      md: "| Column 1 | Column 2 |\n| --- | --- |\n| $CURSOR |  |"
    }
  },
  {
    trigger: "/link",
    label: "Internal note link",
    templates: {
      md: "[[$CURSOR]]",
      norg: "{:$CURSOR:}"
    }
  }
];



function normalizeKey(t) {
  return String(t || "").trim().toLowerCase();
}

function parseTriggersList(rawTrigger) {
  var parts = String(rawTrigger || "").split(",");
  var list = [];
  for (var i = 0; i < parts.length; i++) {
    var t = normalizeKey(parts[i]);
    if (t && list.indexOf(t) === -1)
      list.push(t);
  }
  return list;
}

function getAllTriggers(item) {
  var list = item ? parseTriggersList(item.trigger) : [];
  if (item && Array.isArray(item.aliases)) {
    for (var i = 0; i < item.aliases.length; i++) {
      var a = normalizeKey(item.aliases[i]);
      if (a && list.indexOf(a) === -1)
        list.push(a);
    }
  }
  return list;
}

function mergeSnippets(userList) {
  var result = [];
  var indexByTrigger = {};

  for (var i = 0; i < DEFAULT_SNIPPETS.length; i++) {
    var defItem = JSON.parse(JSON.stringify(DEFAULT_SNIPPETS[i]));
    var defKeys = parseTriggersList(defItem.trigger);
    if (defKeys.length === 0) continue;
    indexByTrigger[defKeys[0]] = result.length;
    result.push(defItem);
  }

  if (!Array.isArray(userList)) {
    return result;
  }

  for (var j = 0; j < userList.length; j++) {
    var u = userList[j];
    if (!u || typeof u !== "object" || !u.trigger) continue;
    var uKeys = parseTriggersList(u.trigger);
    if (uKeys.length === 0) continue;
    var uKey = uKeys[0];

    if (u.disabled === true) {
      if (indexByTrigger[uKey] !== undefined) {
        result[indexByTrigger[uKey]] = null;
      }
      continue;
    }

    var copy = JSON.parse(JSON.stringify(u));
    if (indexByTrigger[uKey] !== undefined) {
      result[indexByTrigger[uKey]] = copy;
    } else {
      indexByTrigger[uKey] = result.length;
      result.push(copy);
    }
  }

  var filtered = [];
  for (var k = 0; k < result.length; k++) {
    if (result[k] !== null) filtered.push(result[k]);
  }
  return filtered;
}

function resolveTemplateForFormat(item, isNorgDoc) {
  if (!item) return null;
  var fmt = isNorgDoc ? "norg" : "md";
  if (item.templates && typeof item.templates === "object") {
    if (typeof item.templates[fmt] === "string") {
      return item.templates[fmt];
    }
    return null;
  }
  if (typeof item.template === "string") {
    return item.template;
  }
  return null;
}

function isInsideExcludedContext(fullText, triggerStartPos) {
  var before = fullText.slice(0, triggerStartPos);

  if (triggerStartPos > 0) {
    var prevChar = fullText.charAt(triggerStartPos - 1);
    if (prevChar !== "\n" && prevChar !== "\(\r\)" && prevChar !== " " && prevChar !== "\t") {
      return true;
    }
  }

  var lastNewline = before.lastIndexOf("\n");
  var linePrefix = before.slice(lastNewline + 1);
  var backtickCount = 0;
  for (var i = 0; i < linePrefix.length; i++) {
    if (linePrefix.charAt(i) === "`") backtickCount++;
  }
  if (backtickCount % 2 === 1) {
    return true;
  }

  var lines = before.split("\n");
  var inFence = false;
  var inNorgCode = false;
  for (var l = 0; l < lines.length; l++) {
    var trimmed = lines[l].trim();
    if (trimmed.indexOf("```") === 0) {
      inFence = !inFence;
    } else if (!inFence) {
      if (trimmed === "@code" || trimmed.indexOf("@code ") === 0) {
        inNorgCode = true;
      } else if (trimmed === "@end") {
        inNorgCode = false;
      }
    }
  }

  return inFence || inNorgCode;
}

function matchPrefix(snippets, prefix, isNorgDoc) {
  if (!Array.isArray(snippets)) return [];
  var q = normalizeKey(prefix);
  if (!q || (q.charAt(0) !== "/" && q.charAt(0) !== "@")) return [];

  var matches = [];
  for (var i = 0; i < snippets.length; i++) {
    var item = snippets[i];
    var tpl = resolveTemplateForFormat(item, isNorgDoc);
    if (tpl === null) continue;

    var triggers = getAllTriggers(item);
    var matchedTrigger = "";
    for (var j = 0; j < triggers.length; j++) {
      if (triggers[j].indexOf(q) === 0) {
        matchedTrigger = triggers[j];
        break;
      }
    }
    if (matchedTrigger !== "") {
      matches.push({
        trigger: item.trigger,
        matchedTrigger: matchedTrigger,
        label: item.label || item.trigger,
        template: tpl
      });
    }
  }
  return matches;
}

function findExactMatch(snippets, word, isNorgDoc) {
  if (!Array.isArray(snippets)) return null;
  var q = normalizeKey(word);
  if (!q || (q.charAt(0) !== "/" && q.charAt(0) !== "@")) return null;

  for (var i = 0; i < snippets.length; i++) {
    var item = snippets[i];
    var tpl = resolveTemplateForFormat(item, isNorgDoc);
    if (tpl === null) continue;

    var triggers = getAllTriggers(item);
    if (triggers.indexOf(q) !== -1) {
      return {
        trigger: item.trigger,
        label: item.label || item.trigger,
        template: tpl
      };
    }
  }
  return null;
}

function pad2(n) {
  return n < 10 ? "0" + n : "" + n;
}

function renderSnippet(rawTemplate, context) {
  var d = new Date();
  var yyyy = String(d.getFullYear());
  var mm = pad2(d.getMonth() + 1);
  var dd = pad2(d.getDate());
  var hh = pad2(d.getHours());
  var min = pad2(d.getMinutes());

  var weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
  var weekday = weekdays[d.getDay()] || "";

  var dateStr = yyyy + "-" + mm + "-" + dd;
  var timeStr = hh + ":" + min;
  var nowStr = dateStr + " " + timeStr;

  var noteTitle = (context && context.noteTitle) ? String(context.noteTitle) : "";
  var vaultName = (context && context.vaultName) ? String(context.vaultName) : "";

  var out = String(rawTemplate || "")
    .replace(/\$NOW/g, nowStr)
    .replace(/\$DATE/g, dateStr)
    .replace(/\$TIME/g, timeStr)
    .replace(/\$YEAR/g, yyyy)
    .replace(/\$MONTH/g, mm)
    .replace(/\$DAY/g, dd)
    .replace(/\$WEEKDAY/g, weekday)
    .replace(/\$NOTE_TITLE/g, noteTitle)
    .replace(/\$VAULT/g, vaultName);

  var cursorToken = "$CURSOR";
  var idx = out.indexOf(cursorToken);
  if (idx !== -1) {
    out = out.slice(0, idx) + out.slice(idx + cursorToken.length);
    return { text: out, cursorOffset: idx };
  }
  return { text: out, cursorOffset: out.length };
}

