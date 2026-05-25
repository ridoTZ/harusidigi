class CsvGuestRow {
  final String name;
  final String phone;
  final String? email;
  final String cardType;

  const CsvGuestRow({
    required this.name,
    required this.phone,
    this.email,
    required this.cardType,
  });
}

class CsvGuestParseResult {
  final List<CsvGuestRow> rows;
  final List<String> errors;

  const CsvGuestParseResult({required this.rows, required this.errors});
}

List<String> parseCsvLine(String line) {
  final result = <String>[];
  final buffer = StringBuffer();
  var inQuotes = false;

  for (var i = 0; i < line.length; i++) {
    final char = line[i];
    if (char == '"') {
      if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
        buffer.write('"');
        i++;
      } else {
        inQuotes = !inQuotes;
      }
    } else if (char == ',' && !inQuotes) {
      result.add(buffer.toString().trim());
      buffer.clear();
    } else {
      buffer.write(char);
    }
  }
  result.add(buffer.toString().trim());
  return result;
}

bool _isCardTypeToken(String value) {
  final upper = value.trim().toUpperCase();
  return upper == 'S' ||
      upper == 'D' ||
      upper == 'SINGLE' ||
      upper == 'DOUBLE';
}

String _normalizeCardType(String raw) {
  final upper = raw.trim().toUpperCase();
  if (upper == 'D' || upper == 'DOUBLE') return 'double';
  return 'single';
}

String? _normalizePhone(String raw) {
  var phone = raw.trim().replaceAll(RegExp(r'\s+'), '');
  if (phone.startsWith('+')) phone = phone.substring(1);
  if (phone.startsWith('0')) phone = '255${phone.substring(1)}';
  if (!phone.startsWith('255')) phone = '255$phone';
  if (!RegExp(r'^255[0-9]{9}$').hasMatch(phone)) return null;
  return phone;
}

String _cardTypeLabel(String cardType) {
  return cardType == 'double' ? 'd' : 'single';
}

String cardTypeDisplayLabel(String? cardType) {
  return _cardTypeLabel((cardType ?? 'single').toString().toLowerCase());
}

CsvGuestParseResult parseGuestsCsv(String contents) {
  final rows = <CsvGuestRow>[];
  final errors = <String>[];
  final lines = contents.split(RegExp(r'\r?\n'));

  for (var i = 0; i < lines.length; i++) {
    final lineNumber = i + 1;
    final line = lines[i].trim();
    if (line.isEmpty) continue;

    final cells = parseCsvLine(line);
    if (cells.every((cell) => cell.trim().isEmpty)) continue;

    if (cells.length < 3) {
      errors.add('Mstari $lineNumber: safu 3 au 4 zinahitajika (jina, simu, [email], aina ya kadi).');
      continue;
    }

    final name = cells[0].trim();
    final phoneRaw = cells[1].trim();
    String? email;
    String cardRaw;

    if (cells.length >= 4) {
      email = cells[2].trim();
      cardRaw = cells[3].trim();
    } else {
      final third = cells[2].trim();
      if (_isCardTypeToken(third)) {
        cardRaw = third;
      } else if (third.contains('@')) {
        email = third;
        cardRaw = 'S';
      } else {
        errors.add('Mstari $lineNumber: aina ya kadi lazima iwe S au D.');
        continue;
      }
    }

    if (name.isEmpty) {
      errors.add('Mstari $lineNumber: jina halipatikani.');
      continue;
    }

    final phone = _normalizePhone(phoneRaw);
    if (phone == null) {
      errors.add('Mstari $lineNumber: simu si sahihi ($phoneRaw). Tumia 255XXXXXXXXX.');
      continue;
    }

    if (!_isCardTypeToken(cardRaw)) {
      errors.add('Mstari $lineNumber: aina ya kadi lazima iwe S au D.');
      continue;
    }

    if (email != null && email.isNotEmpty && !email.contains('@')) {
      errors.add('Mstari $lineNumber: email si sahihi.');
      continue;
    }

    rows.add(
      CsvGuestRow(
        name: name,
        phone: phone,
        email: email == null || email.isEmpty ? null : email,
        cardType: _normalizeCardType(cardRaw),
      ),
    );
  }

  return CsvGuestParseResult(rows: rows, errors: errors);
}
