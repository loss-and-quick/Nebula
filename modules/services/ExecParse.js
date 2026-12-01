.pragma library

function _unescape(raw) {
    let value = "";
    for (let i = 0; i < raw.length; i++) {
        const ch = raw[i];
        if (ch !== "\\") {
            value += ch;
            continue;
        }
        if (++i >= raw.length)
            throw new Error("Trailing backslash in Exec command");

        const escaped = raw[i];
        if (escaped === "s")
            value += " ";
        else if (escaped === "n")
            value += "\n";
        else if (escaped === "t")
            value += "\t";
        else if (escaped === "r")
            value += "\r";
        else if (escaped === "\\")
            value += "\\";
        else
            throw new Error("Unsupported desktop entry escape \\" + escaped);
    }
    return value;
}

function _tokenize(raw) {
    const args = [];
    let arg = "";
    let started = false;
    let quote = "";

    for (let i = 0; i < raw.length; i++) {
        const ch = raw[i];

        if (quote === "'") {
            if (ch === "'")
                quote = "";
            else
                arg += ch;
            started = true;
            continue;
        }

        if (quote === '"') {
            if (ch === '"') {
                quote = "";
                started = true;
                continue;
            }
            if (ch === "\\" && i + 1 < raw.length) {
                const next = raw[i + 1];
                if (next === '"' || next === "`" || next === "$" || next === "\\") {
                    arg += next;
                    i++;
                    started = true;
                    continue;
                }
            }
            arg += ch;
            started = true;
            continue;
        }

        if (ch === " " || ch === "\t" || ch === "\n" || ch === "\r") {
            if (started) {
                args.push(arg);
                arg = "";
                started = false;
            }
            continue;
        }

        if (ch === "'" || ch === '"') {
            quote = ch;
            started = true;
            continue;
        }

        if (ch === "\\") {
            if (i + 1 >= raw.length)
                throw new Error("Trailing backslash in Exec command");
            arg += raw[++i];
            started = true;
            continue;
        }

        arg += ch;
        started = true;
    }

    if (quote !== "")
        throw new Error("Unterminated quote in Exec command");
    if (started)
        args.push(arg);
    return args;
}

function _expand(arg, entry) {
    if (arg === "%i") {
        const icon = String(entry?.icon ?? "");
        return icon.length > 0 ? ["--icon", icon] : [];
    }
    if (/^%[fFuUdDnNvm]$/.test(arg))
        return [];

    let expanded = "";
    for (let i = 0; i < arg.length; i++) {
        const ch = arg[i];
        if (ch !== "%") {
            expanded += ch;
            continue;
        }
        if (++i >= arg.length)
            throw new Error("Incomplete field code in Exec command");

        const code = arg[i];
        if (code === "%")
            expanded += "%";
        else if ("fFuUdDnNvm".indexOf(code) >= 0)
            continue;
        else if (code === "c")
            expanded += String(entry?.name ?? "");
        else if (code === "k")
            expanded += String(entry?.location ?? "");
        else if (code === "i")
            throw new Error("%i must be a separate Exec argument");
        else
            throw new Error("Unsupported Exec field code %" + code);
    }
    return [expanded];
}

function parseExec(raw, entry) {
    if (typeof raw !== "string")
        return [];

    const args = [];
    for (const token of _tokenize(_unescape(raw))) {
        for (const arg of _expand(token, entry))
            args.push(arg);
    }
    return args;
}
