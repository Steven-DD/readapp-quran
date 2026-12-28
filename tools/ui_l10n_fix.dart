// Auto-fixer for UiL10n codemod fallout.
// Fix A: "Undefined name 'context'" on UiL10n lines -> switch to tStatic.
// Fix B: const-cascade errors -> bracket-walk up to the enclosing line that
//        opens the const expression and strip its `const ` token.
// Fix C: import accidentally inserted into `part of` files -> remove there.
// Usage: dart run tools/ui_l10n_fix.dart <analyze.log>
import "dart:io";

final RegExp errRe = RegExp(
  r"^\s*error - (.*) - (.+?):(\d+):(\d+) - ([a-z_]+)\s*$",
);

class Err {
  final String msg, path, code;
  final int line, col;
  Err(this.msg, this.path, this.line, this.col, this.code);
}

void main(List<String> args) {
  final List<Err> errors = [];
  for (final String line in File(args[0]).readAsLinesSync()) {
    final RegExpMatch? m = errRe.firstMatch(line);
    if (m == null) continue;
    errors.add(
      Err(m.group(1)!, m.group(2)!.replaceAll("\\", "/"), int.parse(m.group(3)!), int.parse(m.group(4)!), m.group(5)!),
    );
  }

  int fixA = 0, fixB = 0, fixC = 0;
  final Map<String, List<String>> removedConst = {};

  for (final Err e in errors) {
    final File f = File(e.path);
    if (!f.existsSync()) continue;
    final List<String> lines = f.readAsLinesSync();
    if (e.line - 1 >= lines.length) continue;

    // Fix C: part-of files must not carry imports.
    if (e.code == "non_part_of_directive_in_part" ||
        lines.any((l) => l.trimLeft().startsWith("part of"))) {
      final int idx = lines.indexWhere(
        (l) => l.contains("src/utils/ui_l10n.dart"),
      );
      if (idx != -1) {
        lines.removeAt(idx);
        f.writeAsStringSync(lines.join("\n"));
        fixC++;
        continue;
      }
    }

    // Fix A: no context in scope -> static lookup.
    if ((e.code == "undefined_identifier" && e.msg.contains("'context'")) ||
        (e.code == "implicit_this_reference_in_initializer" &&
            (lines[e.line - 1].contains("UiL10n.t(context)") ||
                lines[e.line - 1].contains("UiL10n.t(context,")))) {
      final String line = lines[e.line - 1];
      if (line.contains("UiL10n.rtl(context")) {
        lines[e.line - 1] = line.replaceFirst(
          "UiL10n.rtl(context)",
          "UiL10n.rtlStatic()",
        );
        f.writeAsStringSync(lines.join("\n"));
        fixA++;
        continue;
      }
      if (line.contains("UiL10n.t(context")) {
        lines[e.line - 1] = line.replaceFirst(
          "UiL10n.t(context, ",
          "UiL10n.tStatic(",
        );
        f.writeAsStringSync(lines.join("\n"));
        fixA++;
        continue;
      }
    }

    // Fix B2: `const X()` whose constructor is no longer const -> drop const.
    if (e.code == "const_with_non_const") {
      final String line = lines[e.line - 1];
      if (line.contains("const ")) {
        lines[e.line - 1] = line.replaceFirst("const ", "");
        f.writeAsStringSync(lines.join("\n"));
        fixB++;
        continue;
      }
    }

    // Fix B3: declarations whose `const` keyword was stripped.
    if (e.code == "missing_const_final_var_or_type") {
      final String line = lines[e.line - 1];
      final RegExp decl = RegExp(r"^(\s*)(static\s+)?([A-Za-z_]\w*)\s*=[^=]");
      final RegExpMatch? m = decl.firstMatch(line);
      if (m != null) {
        final String indent = m.group(1)!;
        final String staticKw = (m.group(2) ?? "").trim();
        lines[e.line - 1] = line.replaceFirst(
          m.group(0)!,
          "$indent${staticKw.isEmpty ? "" : "$staticKw "}final ${m.group(3)} = ",
        );
        f.writeAsStringSync(lines.join("\n"));
        fixB++;
        continue;
      }
    }

    // Fix B: const cascade -> strip enclosing const.
    const Set<String> constCodes = {
      "const_eval_method_invocation",
      "invalid_constant",
      "non_constant_map_value",
      "non_constant_list_element",
      "const_with_non_constant_argument",
    };
    if (constCodes.contains(e.code) &&
        lines[e.line - 1].contains("UiL10n")) {
      // The error line itself may still carry a const token.
      final String own = lines[e.line - 1];
      if (own.contains("const ")) {
        lines[e.line - 1] = own.replaceFirst("const ", "");
        f.writeAsStringSync(lines.join("\n"));
        fixB++;
        continue;
      }
      int balance = 0;
      for (int p = e.line - 1; p >= 0; p--) {
        final String l = lines[p];
        if (p < e.line - 1) {
          final int opens = "[".allMatches(l).length +
              "(".allMatches(l).length +
              "{".allMatches(l).length;
          final int closes = "]".allMatches(l).length +
              ")".allMatches(l).length +
              "}".allMatches(l).length;
          balance += opens - closes;
          if (balance > 0 && l.contains("const ")) {
            lines[p] = l.replaceFirst("const ", "");
            removedConst.putIfAbsent(e.path, () => []).add("${p + 1}");
            f.writeAsStringSync(lines.join("\n"));
            fixB++;
            break;
          }
        }
      }
    }
  }

  removedConst.forEach((k, v) {
    stderr.writeln("const stripped $k @ $v");
  });
  stderr.writeln("fixA (tStatic): $fixA");
  stderr.writeln("fixB (const): $fixB");
  stderr.writeln("fixC (part import): $fixC");
}
