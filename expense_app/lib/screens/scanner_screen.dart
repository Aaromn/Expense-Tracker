import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../models/expense.dart';

const List<String> scannerCategories = [
  'Food',
  'Transport',
  'Entertainment',
  'Utilities',
  'Shopping',
  'Other',
];

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key, this.onExpensesAdded});

  final VoidCallback? onExpensesAdded;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final _picker = ImagePicker();
  final _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
  final List<_ExpenseDraft> _drafts = [];

  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;
  String? _rawText;
  bool _isScanning = false;
  bool _isSaving = false;

  bool get _canRunTextRecognition {
    return !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
  }

  @override
  void dispose() {
    _textRecognizer.close();
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  Future<void> _pickReceipt(ImageSource source) async {
    if (!_canRunTextRecognition) {
      _showMessage('Receipt scanning is available on Android and iOS.');
      return;
    }

    final image = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1800,
    );

    if (image == null) return;

    final bytes = await image.readAsBytes();

    for (final draft in _drafts) {
      draft.dispose();
    }

    setState(() {
      _selectedImage = image;
      _selectedImageBytes = bytes;
      _rawText = null;
      _drafts.clear();
      _isScanning = true;
    });

    try {
      final recognizedText = await _textRecognizer.processImage(
        InputImage.fromFilePath(image.path),
      );
      final lines = _extractLines(recognizedText);
      final parsedDrafts = _parseReceiptLines(lines);

      if (!mounted) return;

      setState(() {
        _rawText = recognizedText.text;
        _drafts.addAll(parsedDrafts);
        _isScanning = false;
      });

      if (parsedDrafts.isEmpty) {
        _showMessage('No expense lines were found. Try a clearer photo.');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isScanning = false);
      _showMessage('Could not scan this receipt.');
    }
  }

  List<String> _extractLines(RecognizedText recognizedText) {
    final lines = <String>[];
    for (final block in recognizedText.blocks) {
      for (final line in block.lines) {
        final text = line.text.trim();
        if (text.isNotEmpty) {
          lines.add(text);
        }
      }
    }
    return lines;
  }

  List<_ExpenseDraft> _parseReceiptLines(List<String> lines) {
    final receiptDate = _findReceiptDate(lines) ?? _formatDate(DateTime.now());
    final category = _guessReceiptCategory(lines);
    _ReceiptLineCandidate? totalCandidate;
    _ReceiptLineCandidate? largestCandidate;

    for (final line in lines) {
      final isTotalLine = _looksLikeTotalLine(line);
      final candidate = _parseMoneyLine(
        line,
        receiptDate,
        allowNonItemLine: isTotalLine,
      );
      if (candidate == null) continue;

      if (largestCandidate == null ||
          candidate.amount > largestCandidate.amount) {
        largestCandidate = candidate;
      }

      if (isTotalLine) {
        if (totalCandidate == null ||
            candidate.amount > totalCandidate.amount) {
          totalCandidate = candidate.copyWith(description: 'Receipt total');
        }
      }
    }

    final fallbackCandidate = totalCandidate ?? largestCandidate;

    if (fallbackCandidate == null) return [];

    return [
      _ExpenseDraft(
        amount: fallbackCandidate.amount.toStringAsFixed(2),
        category: category,
        description: '',
        date: fallbackCandidate.date,
      ),
    ];
  }

  _ReceiptLineCandidate? _parseMoneyLine(
    String line,
    String date, {
    bool allowNonItemLine = false,
  }) {
    final matches = _moneyPattern.allMatches(line).toList();
    if (matches.isEmpty) return null;

    final moneyMatch = matches.last;
    final amount = _parseMoneyMatch(moneyMatch);
    if (amount == null || amount <= 0) return null;

    final description = line
        .replaceRange(moneyMatch.start, moneyMatch.end, '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[\-*#:\s]+'), '')
        .replaceAll(RegExp(r'[\-*:,\s]+$'), '')
        .trim();

    if (!allowNonItemLine && _looksLikeNonItemLine(line)) return null;

    return _ReceiptLineCandidate(
      amount: amount,
      category: 'Other',
      description: description.isEmpty ? 'Receipt total' : description,
      date: date,
    );
  }

  double? _parseMoneyMatch(RegExpMatch match) {
    final dollars = match.group(1)?.replaceAll(RegExp('[oO]'), '0');
    final cents = match.group(2)?.replaceAll(RegExp('[oO]'), '0');

    if (dollars == null || cents == null) return null;

    return double.tryParse('$dollars.$cents');
  }

  String? _findReceiptDate(List<String> lines) {
    for (final line in lines) {
      final slashMatch = RegExp(
        r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})\b',
      ).firstMatch(line);
      if (slashMatch != null) {
        final month = int.tryParse(slashMatch.group(1)!);
        final day = int.tryParse(slashMatch.group(2)!);
        var year = int.tryParse(slashMatch.group(3)!);
        if (month != null && day != null && year != null) {
          if (year < 100) year += 2000;
          return _formatDate(DateTime(year, month, day));
        }
      }

      final isoMatch = RegExp(
        r'\b(\d{4})[/-](\d{1,2})[/-](\d{1,2})\b',
      ).firstMatch(line);
      if (isoMatch != null) {
        final year = int.tryParse(isoMatch.group(1)!);
        final month = int.tryParse(isoMatch.group(2)!);
        final day = int.tryParse(isoMatch.group(3)!);
        if (year != null && month != null && day != null) {
          return _formatDate(DateTime(year, month, day));
        }
      }
    }
    return null;
  }

  bool _looksLikeTotalLine(String line) {
    final lower = line.toLowerCase();
    return lower.contains('total') ||
        lower.contains('amount due') ||
        lower.contains('balance');
  }

  bool _looksLikeNonItemLine(String line) {
    final lower = line.toLowerCase();
    const blockedWords = [
      'subtotal',
      'tax',
      'change',
      'rewards',
      'join',
      'cash',
      'credit',
      'debit',
      'visa',
      'mastercard',
      'bank',
      'amex',
      'payment',
      'tender',
      'approval',
      'auth',
      'card',
    ];

    return blockedWords.any(lower.contains);
  }

  String _guessReceiptCategory(List<String> lines) {
    final receiptText = lines.join(' ').toLowerCase();

    for (final rule in _categoryRules) {
      if (rule.matches(receiptText)) {
        return rule.category;
      }
    }

    return 'Other';
  }

  Future<void> _saveDrafts() async {
    if (_isSaving) return;

    final selectedDrafts = _drafts.where((draft) => draft.isIncluded).toList();
    if (selectedDrafts.isEmpty) {
      _showMessage('Select at least one expense to save.');
      return;
    }

    final rows = <Map<String, Object?>>[];
    for (final draft in selectedDrafts) {
      final amount = double.tryParse(draft.amountController.text);
      final date = draft.dateController.text.trim();
      if (amount == null || amount <= 0 || date.isEmpty) {
        _showMessage('Each selected expense needs an amount and date.');
        return;
      }

      rows.add({
        'amount': amount,
        'category': draft.category,
        'description': draft.descriptionController.text.trim(),
        'date': date,
      });
    }

    setState(() => _isSaving = true);

    try {
      final db = await Expense.openExpenseDatabase();
      await db.transaction((txn) async {
        for (final row in rows) {
          await txn.insert('expense', row);
        }
      });

      widget.onExpensesAdded?.call();

      if (!mounted) return;

      for (final draft in _drafts) {
        draft.dispose();
      }

      setState(() {
        _drafts.clear();
        _selectedImage = null;
        _selectedImageBytes = null;
        _rawText = null;
        _isSaving = false;
      });

      _showMessage(
        '${rows.length} expense${rows.length == 1 ? '' : 's'} saved.',
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showMessage('Could not save scanned expenses.');
    }
  }

  Future<void> _pickDraftDate(_ExpenseDraft draft) async {
    DateTime initialDate = DateTime.now();
    final parts = draft.dateController.text.split('-');
    if (parts.length == 3) {
      final year = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      final day = int.tryParse(parts[2]);
      if (year != null && month != null && day != null) {
        initialDate = DateTime(year, month, day);
      }
    }

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );

    if (pickedDate != null) {
      setState(() {
        draft.dateController.text = _formatDate(pickedDate);
      });
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month}-${date.day}';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isScanning
                    ? null
                    : () => _pickReceipt(ImageSource.gallery),
                icon: const Icon(Icons.photo_library),
                label: const Text('Upload Receipt'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isScanning
                    ? null
                    : () => _pickReceipt(ImageSource.camera),
                icon: const Icon(Icons.camera_alt),
                label: const Text('Take Photo'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_selectedImageBytes != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              _selectedImageBytes!,
              height: 220,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        if (_isScanning)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (!_isScanning && _selectedImage == null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Upload or take a receipt photo to find expense entries.',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        if (_drafts.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Review scanned expenses',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          ..._drafts.map(_buildDraftCard),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : _saveDrafts,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(_isSaving ? 'Saving...' : 'Confirm Expenses'),
            ),
          ),
        ],
        if (_rawText != null && _rawText!.trim().isNotEmpty) ...[
          const SizedBox(height: 20),
          ExpansionTile(
            title: const Text('Detected receipt text'),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: SelectableText(_rawText!),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildDraftCard(_ExpenseDraft draft) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Checkbox(
                  value: draft.isIncluded,
                  onChanged: (value) {
                    setState(() => draft.isIncluded = value ?? true);
                  },
                ),
                Expanded(
                  child: TextField(
                    controller: draft.descriptionController,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove',
                  onPressed: () {
                    setState(() {
                      _drafts.remove(draft);
                      draft.dispose();
                    });
                  },
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: draft.amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      prefixText: '\$ ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: draft.category,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      border: OutlineInputBorder(),
                    ),
                    items: scannerCategories
                        .map(
                          (category) => DropdownMenuItem(
                            value: category,
                            child: Text(category),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => draft.category = value);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: draft.dateController,
              decoration: const InputDecoration(
                labelText: 'Date of Expense',
                prefixIcon: Icon(Icons.calendar_today),
                border: OutlineInputBorder(),
              ),
              readOnly: true,
              onTap: () => _pickDraftDate(draft),
            ),
          ],
        ),
      ),
    );
  }
}

final _moneyPattern = RegExp(
  r'(?:\$|usd)?\s*(\d{1,5})\s*\.\s*(\d{2})\b',
  caseSensitive: false,
);

const List<_CategoryRule> _categoryRules = [
  _CategoryRule(
    category: 'Transport',
    keywords: [
      'shell',
      'chevron',
      'exxon',
      'mobil',
      'bp',
      'sunoco',
      'marathon',
      'speedway',
      'circle k',
      'valero',
      'citgo',
      'conoco',
      'phillips 66',
      '76',
      'arco',
      'wawa',
      'sheetz',
      'kum & go',
      'quiktrip',
      'racetrac',
      'raceway',
      'pilot',
      'flying j',
      'love\'s',
      'murphy usa',
      'casey\'s',
      'gas',
      'fuel',
      'diesel',
      'uber',
      'lyft',
      'taxi',
      'cab',
      'parking',
      'meter',
      'toll',
      'train',
      'metro',
      'subway',
      'amtrak',
      'mta',
      'bart',
      'cta',
      'sept',
      'bus',
      'transit',
      'airport',
      'airlines',
      'delta',
      'united',
      'southwest',
      'american airlines',
      'jetblue',
      'hertz',
      'avis',
      'enterprise',
      'budget car',
    ],
  ),
  _CategoryRule(
    category: 'Entertainment',
    keywords: [
      'amc',
      'regal',
      'cinemark',
      'movie',
      'cinema',
      'theatre',
      'theater',
      'ticketmaster',
      'stubhub',
      'eventbrite',
      'concert',
      'arena',
      'stadium',
      'bowling',
      'arcade',
      'golf',
      'topgolf',
      'netflix',
      'hulu',
      'disney+',
      'disney plus',
      'spotify',
      'apple music',
      'youtube',
      'hbo',
      'max',
      'paramount',
      'peacock',
      'audible',
      'steam',
      'playstation',
      'xbox',
      'nintendo',
      'game',
      'museum',
      'zoo',
      'aquarium',
      'park admission',
    ],
  ),
  _CategoryRule(
    category: 'Utilities',
    keywords: [
      'electric',
      'electricity',
      'power',
      'energy',
      'utility',
      'utilities',
      'water',
      'sewer',
      'gas bill',
      'internet',
      'wifi',
      'broadband',
      'fiber',
      'phone bill',
      'mobile',
      'wireless',
      'verizon',
      'at&t',
      'att',
      't-mobile',
      'tmobile',
      'xfinity',
      'comcast',
      'spectrum',
      'cox',
      'frontier',
      'centurylink',
      'optimum',
      'dish',
      'directv',
      'pg&e',
      'duke energy',
      'con edison',
      'edison',
      'national grid',
      'dominion energy',
      'waste management',
      'republic services',
    ],
  ),
  _CategoryRule(
    category: 'Food',
    keywords: [
      'restaurant',
      'cafe',
      'coffee',
      'bakery',
      'deli',
      'bistro',
      'bar & grill',
      'grill',
      'kitchen',
      'diner',
      'pizza',
      'burger',
      'taco',
      'sushi',
      'noodle',
      'ramen',
      'bbq',
      'barbecue',
      'starbucks',
      'dunkin',
      'dutch bros',
      'peet\'s',
      'mcdonald',
      'burger king',
      'wendy\'s',
      'taco bell',
      'chipotle',
      'subway',
      'panera',
      'chick-fil-a',
      'chick fil a',
      'popeyes',
      'kfc',
      'pizza hut',
      'domino',
      'papa john',
      'little caesars',
      'five guys',
      'shake shack',
      'in-n-out',
      'sonic',
      'arbys',
      'arby\'s',
      'dairy queen',
      'qdoba',
      'panda express',
      'olive garden',
      'applebee',
      'chili\'s',
      'buffalo wild wings',
      'ihop',
      'denny',
      'waffle house',
      'cracker barrel',
      'cheesecake factory',
      'sweetgreen',
      'wingstop',
      'jersey mike',
      'jimmy john',
      'raising cane',
      'canes',
      'food',
      'burrito',
      'grocery',
      'market',
      'supermarket',
      'produce',
      'fruit',
      'vegetable',
      'apple',
      'banana',
      'orange',
      'pear',
      'grapes',
      'strawberry',
      'blueberry',
      'kiwi',
      'watermelon',
      'lemon',
      'raspberry',
      'milk',
      'cheese',
      'yogurt',
      'trader joe',
      'whole foods',
      'burger',
      'cheeseburger',
      'fries',
      'french fries',
      'pizza',
      'slice',
      'pepperoni',
      'pasta',
      'spaghetti',
      'lasagna',
      'mac and cheese',
      'chicken',
      'grilled chicken',
      'fried chicken',
      'chicken sandwich',
      'wings',
      'steak',
      'ribeye',
      'tacos',
      'burrito',
      'quesadilla',
      'nachos',
      'sushi',
      'roll',
      'ramen',
      'noodles',
      'dumplings',
      'rice',
      'fried rice',
      'salad',
      'caesar salad',
      'wrap',
      'sandwich',
      'sub',
      'panini',
      'hot dog',
      'sausage',
      'egg',
      'omelette',
      'pancakes',
      'waffles',
      'toast',
      'bagel',
      'donut',
      'croissant',
      'muffin',
      'cake',
      'cupcake',
      'cookie',
      'ice cream',
      'milkshake',
      'smoothie',
      'coffee',
      'latte',
      'cappuccino',
      'espresso',
      'tea',
      'soda',
      'cola',
      'juice',
      'water',
      'kroger',
      'publix',
      'safeway',
      'albertsons',
      'meijer',
      'aldi',
      'lid l',
      'lidl',
      'heb',
      'h-e-b',
      'wegmans',
      'giant',
      'stop & shop',
      'shoprite',
      'winco',
      'food lion',
      'ralphs',
      'vons',
      'sprouts',
      'fresh market',
    ],
  ),
  _CategoryRule(
    category: 'Shopping',
    keywords: [
      'walmart',
      'target',
      'costco',
      'sam\'s club',
      'sams club',
      'amazon',
      'best buy',
      'home depot',
      'lowe\'s',
      'lowes',
      'menards',
      'ace hardware',
      'harbor freight',
      'ikea',
      'tj maxx',
      't.j. maxx',
      'marshalls',
      'ross',
      'nordstrom',
      'macy',
      'kohl',
      'jcpenny',
      'jcpenney',
      'sephora',
      'ulta',
      'cvs',
      'walgreens',
      'rite aid',
      'dollar general',
      'family dollar',
      'dollar tree',
      'five below',
      'staples',
      'office depot',
      'petco',
      'petsmart',
      'gamestop',
      'apple store',
      'microsoft store',
      'nike',
      'adidas',
      'old navy',
      'gap',
      'zara',
      'h&m',
      'forever 21',
      'urban outfitters',
      'store',
      'retail',
      'clothing',
      'apparel',
      'pharmacy',
      'hardware',
      'electronics',
      'department',
    ],
  ),
];

class _CategoryRule {
  const _CategoryRule({required this.category, required this.keywords});

  final String category;
  final List<String> keywords;

  bool matches(String receiptText) {
    return keywords.any((keyword) {
      final escapedKeyword = RegExp.escape(keyword);
      final pattern = RegExp(
        '(^|[^a-z0-9])$escapedKeyword([^a-z0-9]|\$)',
        caseSensitive: false,
      );
      return pattern.hasMatch(receiptText);
    });
  }
}

class _ReceiptLineCandidate {
  const _ReceiptLineCandidate({
    required this.amount,
    required this.category,
    required this.description,
    required this.date,
  });

  final double amount;
  final String category;
  final String description;
  final String date;

  _ReceiptLineCandidate copyWith({String? description}) {
    return _ReceiptLineCandidate(
      amount: amount,
      category: category,
      description: description ?? this.description,
      date: date,
    );
  }
}

class _ExpenseDraft {
  _ExpenseDraft({
    required String amount,
    required this.category,
    required String description,
    required String date,
  }) : amountController = TextEditingController(text: amount),
       descriptionController = TextEditingController(text: description),
       dateController = TextEditingController(text: date);

  final TextEditingController amountController;
  final TextEditingController descriptionController;
  final TextEditingController dateController;
  String category;
  bool isIncluded = true;

  void dispose() {
    amountController.dispose();
    descriptionController.dispose();
    dateController.dispose();
  }
}
