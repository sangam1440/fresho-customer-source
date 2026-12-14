
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:apk_sideload/install_apk.dart';
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  if (FirebaseAuth.instance.currentUser == null) {
    await FirebaseAuth.instance.signInAnonymously();
  }

  runApp(const FreshoApp());
}

class FreshoApp extends StatelessWidget {
  const FreshoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FRESHO',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF168A45),
        ),
        scaffoldBackgroundColor: Colors.white,
        useMaterial3: true,
      ),
      home: const FreshoUpdateGate(),
    );
  }
}

class FreshoHomeScreen extends StatefulWidget {
  const FreshoHomeScreen({super.key});

  @override
  State<FreshoHomeScreen> createState() => _FreshoHomeScreenState();
}

class _FreshoHomeScreenState extends State<FreshoHomeScreen> {
  static const Color green = Color(0xFF168A45);

  int selectedIndex = 0;
  String? selectedCategory;
  String searchQuery = '';

  final Map<String, int> cart = {};

  final _checkoutFormKey = GlobalKey<FormState>();
  final TextEditingController _customerNameController =
      TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  bool _isSavingOrder = false;
  double? _customerLatitude;
  double? _customerLongitude;
  bool _isGettingLocation = false;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _productsSubscription;
  List<Map<String, dynamic>> products = [];
  bool _isLoadingProducts = true;
  String? _productsError;

  @override
  void initState() {
    super.initState();
    _productsSubscription = FirebaseFirestore.instance
        .collection('products')
        .snapshots()
        .listen((snapshot) {
      final loadedProducts = snapshot.docs
          .map((doc) {
            final data = doc.data();
            final available = data['isAvailable'] as bool? ?? true;
            final price = (data['pricePerKg'] as num?)?.toInt() ?? 0;
            final stock = (data['stock'] as num?) ?? 0;
            return <String, dynamic>{
              'id': doc.id,
              'name': data['name']?.toString() ?? '',
              'category': data['category']?.toString() ?? '',
              'price': price,
              'imageUrl': data['imageUrl']?.toString() ?? '',
              // Admin Panel will store the selected PNG filename here.
              'imageAsset': data['imageAsset']?.toString() ?? '',
              'description': data['description']?.toString() ?? '',
              'stock': stock,
              'isAvailable': available,
              'emoji': productEmoji(data['name']?.toString() ?? '', data['category']?.toString() ?? ''),
            };
          })
          .where((product) =>
              product['name'].toString().trim().isNotEmpty &&
              product['category'].toString().trim().isNotEmpty &&
              product['price'] > 0 &&
              product['isAvailable'] == true)
          .toList();

      if (!mounted) return;
      setState(() {
        products = loadedProducts;
        _isLoadingProducts = false;
        _productsError = null;
      });
    }, onError: (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingProducts = false;
        _productsError = error.toString();
      });
    });
  }

  // Product emoji is selected from the actual vegetable name, not only
  // its broad category. This prevents products such as Muli under
  // "Root Vegetables" from incorrectly receiving another vegetable's emoji.
  String productEmoji(String name, String category) {
    final value = name.toLowerCase().trim();
    final normalized = value.replaceAll(RegExp(r'[^a-z0-9\u0900-\u097F]'), '');

    bool hasAny(List<String> names) => names.any((item) {
      final key = item.toLowerCase().replaceAll(
        RegExp(r'[^a-z0-9\u0900-\u097F]'), '',
      );
      return normalized == key || normalized.contains(key);
    });

    if (hasAny(['tamatar', 'tomato', 'टमाटर'])) return '🍅';
    if (hasAny(['pyaz', 'pyaaz', 'onion', 'प्याज'])) return '🧅';
    if (hasAny(['aloo', 'alu', 'potato', 'आलू'])) return '🥔';
    if (hasAny(['muli', 'mooli', 'radish', 'मूली'])) return '🥕';
    if (hasAny(['gajar', 'carrot', 'गाजर'])) return '🥕';
    if (hasAny(['shaljam', 'shalgam', 'turnip', 'शलजम'])) return '🥕';
    if (hasAny(['chukandar', 'beetroot', 'beet', 'चुकंदर'])) return '🫜';
    if (hasAny(['palak', 'spinach', 'पालक'])) return '🥬';
    if (hasAny(['methi', 'fenugreek', 'मेथी'])) return '🌿';
    if (hasAny(['bathua', 'बथुआ'])) return '🌿';
    if (hasAny(['sarson', 'mustard greens', 'mustard leaves', 'सरसों'])) return '🥬';
    if (hasAny(['chaulai', 'amaranth', 'चौलाई'])) return '🥬';
    if (hasAny(['gobi', 'cauliflower', 'फूलगोभी', 'फूल गोभी'])) return '🥦';
    if (hasAny(['patta gobi', 'cabbage', 'band gobhi', 'बंदगोभी'])) return '🥬';
    if (hasAny(['broccoli'])) return '🥦';
    if (hasAny(['capsicum', 'shimla mirch', 'bell pepper', 'शिमला मिर्च'])) return '🫑';
    if (hasAny(['hari mirch', 'green chilli', 'chilli', 'mirch', 'हरी मिर्च'])) return '🌶️';
    if (hasAny(['baingan', 'brinjal', 'eggplant', 'बैंगन'])) return '🍆';
    if (hasAny(['bhindi', 'okra', 'lady finger', 'भिंडी'])) return '🥒';
    if (hasAny(['kheera', 'khira', 'cucumber', 'खीरा'])) return '🥒';
    if (hasAny(['lauki', 'bottle gourd', 'घीया', 'लौकी'])) return '🥒';
    if (hasAny(['tori', 'turai', 'ridge gourd', 'तोरी', 'तुरई'])) return '🥒';
    if (hasAny(['tinda', 'apple gourd', 'टिंडा'])) return '🥒';
    if (hasAny(['karela', 'bitter gourd', 'bitter melon', 'करेला'])) return '🥒';
    if (hasAny(['parwal', 'pointed gourd', 'परवल'])) return '🥒';
    if (hasAny(['kundru', 'tindora', 'ivy gourd', 'कुंदरू'])) return '🥒';
    if (hasAny(['chichinda', 'snake gourd', 'चिचिंडा'])) return '🥒';
    if (hasAny(['kaddu', 'pumpkin', 'कद्दू'])) return '🎃';
    if (hasAny(['kaccha papita', 'raw papaya', 'green papaya', 'कच्चा पपीता'])) return '🥬';
    if (hasAny(['matar', 'peas', 'green peas', 'मटर'])) return '🫛';
    if (hasAny(['sem', 'flat beans', 'सेम'])) return '🫛';
    if (hasAny(['beans', 'french beans', 'green beans', 'फली'])) return '🫛';
    if (hasAny(['lobia', 'cowpea', 'लोबिया'])) return '🫛';
    if (hasAny(['gawar', 'cluster beans', 'ग्वार'])) return '🫛';
    if (hasAny(['makka', 'corn', 'sweet corn', 'भुट्टा', 'मक्का'])) return '🌽';
    if (hasAny(['lahsun', 'garlic', 'लहसुन'])) return '🧄';
    if (hasAny(['adrak', 'ginger', 'अदरक'])) return '🫚';
    if (hasAny(['arbi', 'colocasia', 'taro', 'अरबी'])) return '🥔';
    if (hasAny(['shakarkand', 'sweet potato', 'शकरकंद'])) return '🍠';
    if (hasAny(['yam', 'jimikand', 'suran', 'जिमीकंद', 'सूरन'])) return '🥔';
    if (hasAny(['lemon', 'nimbu', 'नींबू'])) return '🍋';
    if (hasAny(['curry leaves', 'kadi patta', 'करी पत्ता'])) return '🌿';
    if (hasAny(['dhaniya', 'coriander', 'cilantro', 'धनिया'])) return '🌿';
    if (hasAny(['pudina', 'mint', 'पुदीना'])) return '🌿';
    if (hasAny(['spring onion', 'hara pyaz', 'green onion'])) return '🧅';
    if (hasAny(['spring garlic', 'hara lahsun'])) return '🧄';

    // Common Himalayan / pahadi vegetables and greens.
    if (hasAny(['lingda', 'lingad', 'lingru', 'fiddlehead fern', 'लिंगड़ा'])) return '🌿';
    if (hasAny(['gaderi', 'pahadi arbi', 'पहाड़ी गडेरी'])) return '🥔';
    if (hasAny(['kandali', 'bichhu ghaas', 'stinging nettle', 'कंडाली'])) return '🌿';
    if (hasAny(['pahadi aloo', 'mountain potato', 'पहाड़ी आलू'])) return '🥔';
    if (hasAny(['pahadi muli', 'mountain radish', 'पहाड़ी मूली'])) return '🥕';
    if (hasAny(['jakhya', 'jakhiya'])) return '🌿';
    if (hasAny(['gandrayani', 'gandrayan'])) return '🌿';
    if (hasAny(['chakot', 'chokh', 'pahadi saag'])) return '🥬';
    if (hasAny(['bhangjeera', 'bhangira'])) return '🌿';

    // Unknown vegetables get a neutral vegetable-basket symbol, never
    // a misleading Palak symbol. Add new name aliases here when needed.
    return '🥗';
  }

  String categoryEmoji(String category) {
    final value = category.toLowerCase().trim();
    if (value.contains('tamatar') || value.contains('tomato')) return '🍅';
    if (value.contains('pyaz') || value.contains('onion')) return '🧅';
    if (value == 'aloo' || value == 'potato') return '🥔';
    if (value.contains('palak') || value.contains('spinach')) return '🥬';
    if (value.contains('gajar') || value.contains('carrot')) return '🥕';
    if (value.contains('gobi') || value.contains('cauliflower')) return '🥦';
    if (value.contains('capsicum') || value.contains('shimla')) return '🫑';
    if (value.contains('baingan') || value.contains('brinjal')) return '🍆';
    // A broad category such as "Root Vegetables" cannot identify one item.
    return '🥗';
  }

  List<Map<String, String>> get categories {
    final uniqueCategories = <String>{};
    for (final product in products) {
      final category = product['category'].toString().trim();
      if (category.isNotEmpty) uniqueCategories.add(category);
    }
    return uniqueCategories
        .map((name) => {'name': name, 'emoji': categoryEmoji(name)})
        .toList();
  }

  Widget buildProductImage(Map<String, dynamic> product,
      {double size = 65, double emojiSize = 38}) {
    final rawAsset = product['imageAsset']?.toString().trim() ?? '';
    final imageUrl = product['imageUrl']?.toString().trim() ?? '';
    final emoji = product['emoji']?.toString() ?? '🥗';

    // Admin can save either just the PNG filename or its full asset path.
    String assetPath = rawAsset;
    if (assetPath.isNotEmpty && !assetPath.startsWith('lib/')) {
      assetPath = 'lib/assets/images/$assetPath';
    }

    Widget fallback() => imageUrl.isNotEmpty
        ? Image.network(
            imageUrl,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => Text(
              emoji,
              style: TextStyle(fontSize: emojiSize),
            ),
          )
        : Text(emoji, style: TextStyle(fontSize: emojiSize));

    Widget image;
    if (assetPath.isNotEmpty) {
      image = Image.asset(
        assetPath,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => fallback(),
      );
    } else {
      image = fallback();
    }

    return Container(
      height: size,
      width: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFEAF5E9),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox.expand(child: image),
    );
  }

  @override
  void dispose() {
    _productsSubscription?.cancel();
    _customerNameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  int get cartCount {
    return cart.values.fold(0, (total, quantity) => total + quantity);
  }

  int get cartTotal {
    int total = 0;

    for (final product in products) {
      final quantity = cart[product['name']] ?? 0;
      total += (product['price'] as num).toInt() * quantity;
    }

    return total;
  }

  void openCategory(String category) {
    setState(() {
      selectedCategory = category;
      selectedIndex = 1;
    });
  }

  void changeQuantity(String name, int change) {
    setState(() {
      final current = cart[name] ?? 0;
      final updated = current + change;

      if (updated <= 0) {
        cart.remove(name);
      } else {
        cart[name] = updated;
      }
    });
  }

  Widget buildQuantityControl(String name) {
    final quantity = cart[name] ?? 0;

    if (quantity == 0) {
      return ElevatedButton(
        onPressed: () => changeQuantity(name, 1),
        style: ElevatedButton.styleFrom(
          backgroundColor: green,
          foregroundColor: Colors.white,
        ),
        child: const Text('ADD'),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: () => changeQuantity(name, -1),
          icon: const Icon(Icons.remove_circle_outline),
          color: green,
        ),
        Text(
          '$quantity',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        IconButton(
          onPressed: () => changeQuantity(name, 1),
          icon: const Icon(Icons.add_circle),
          color: green,
        ),
      ],
    );
  }

  Widget buildHomePage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            onChanged: (value) {
              setState(() {
                searchQuery = value;
                selectedIndex = 2;
              });
            },
            decoration: InputDecoration(
              hintText: 'Search vegetables...',
              prefixIcon: const Icon(Icons.search, color: green),
              filled: true,
              fillColor: const Color(0xFFF3F6F1),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFE6F5E9),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fresh Sabzi',
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                    color: green,
                  ),
                ),
                const SizedBox(height: 6),
                const Text('Seedha Aapke Ghar Tak!'),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      selectedCategory = null;
                      selectedIndex = 1;
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Order Now'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Our Categories',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    selectedCategory = null;
                    selectedIndex = 1;
                  });
                },
                child: const Text(
                  'See All →',
                  style: TextStyle(color: green),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          buildCategoryGrid(),
        ],
      ),
    );
  }

  Widget buildCategoryGrid() {
    if (_isLoadingProducts) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(color: green),
        ),
      );
    }
    if (_productsError != null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text('Products load nahi ho paaye. $_productsError'),
      );
    }
    if (categories.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Text('Abhi products available nahi hain.'),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: categories.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        // Slightly taller cards give two-line category names enough room.
        childAspectRatio: 0.72,
      ),
      itemBuilder: (context, index) {
        final item = categories[index];
        final categoryProduct = products.firstWhere(
          (product) => product['category'] == item['name'],
          orElse: () => <String, dynamic>{},
        );

        return InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () => openCategory(item['name']!),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF3F6F1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (categoryProduct.isNotEmpty)
                  buildProductImage(
                    categoryProduct,
                    size: 58,
                    emojiSize: 32,
                  )
                else
                  Text(
                    item['emoji']!,
                    style: const TextStyle(fontSize: 38),
                  ),
                const SizedBox(height: 8),
                Text(
                  item['name']!,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget buildProductCard(Map<String, dynamic> product) {
    final name = product['name'] as String;

    return Card(
      color: const Color(0xFFF8FAF7),
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              height: 65,
              width: 65,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF5E9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: buildProductImage(product),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '₹${product['price']} / kg',
                    style: const TextStyle(
                      color: green,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
            buildQuantityControl(name),
          ],
        ),
      ),
    );
  }

  Widget buildProductsPage() {
    final filteredProducts = products.where((product) {
      return product['category'] == selectedCategory;
    }).toList();

    if (_isLoadingProducts) {
      return const Center(child: CircularProgressIndicator(color: green));
    }
    if (_productsError != null) {
      return Center(child: Text('Products load nahi ho paaye.\n$_productsError'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () {
                setState(() {
                  selectedCategory = null;
                });
              },
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: Text(
                selectedCategory ?? 'Products',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (filteredProducts.isEmpty)
          const Text('No products found.')
        else
          ...filteredProducts.map(buildProductCard),
      ],
    );
  }

  Widget buildCategoriesPage() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'All Categories',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        buildCategoryGrid(),
      ],
    );
  }

  Widget buildSearchPage() {
    final results = products.where((product) {
      return product['name']
          .toString()
          .toLowerCase()
          .contains(searchQuery.toLowerCase());
    }).toList();

    if (_isLoadingProducts) {
      return const Center(child: CircularProgressIndicator(color: green));
    }
    if (_productsError != null) {
      return Center(child: Text('Products load nahi ho paaye.\n$_productsError'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Search Vegetables',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          onChanged: (value) {
            setState(() {
              searchQuery = value;
            });
          },
          decoration: InputDecoration(
            hintText: 'Search sabzi...',
            prefixIcon: const Icon(Icons.search, color: green),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 16),
        ...results.map(buildProductCard),
      ],
    );
  }

  Widget buildCartPage() {
    final cartProducts = products.where((product) {
      return (cart[product['name']] ?? 0) > 0;
    }).toList();

    if (_isLoadingProducts) {
      return const Center(child: CircularProgressIndicator(color: green));
    }
    if (_productsError != null) {
      return Center(child: Text('Products load nahi ho paaye.\n$_productsError'));
    }

    if (cartProducts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.shopping_cart_outlined,
              size: 80,
              color: Colors.grey,
            ),
            const SizedBox(height: 15),
            const Text(
              'Your Cart is Empty',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text('Add some fresh vegetables!'),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  selectedIndex = 1;
                  selectedCategory = null;
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
              ),
              child: const Text('Shop Now'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'My Cart',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              ...cartProducts.map((product) {
                final name = product['name'] as String;
                final quantity = cart[name] ?? 0;
                final price = (product['price'] as num).toInt();

                return Card(
                  elevation: 0,
                  color: const Color(0xFFF8FAF7),
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        buildProductImage(product, size: 52, emojiSize: 30),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text('₹$price / kg'),
                              const SizedBox(height: 5),
                              Text(
                                'Subtotal: ₹${price * quantity}',
                                style: const TextStyle(
                                  color: green,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        buildQuantityControl(name),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Amount',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '₹$cartTotal',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: green,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: openCheckout,
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
              ),
              child: Text(
                'Place Order • ₹$cartTotal',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
  Future<void> openCheckout() async {
  final user = FirebaseAuth.instance.currentUser;

  if (user != null) {
    try {
      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!mounted) return;

      final data = profile.data();

      if (data != null) {
        _customerNameController.text =
            data['name']?.toString() ?? '';

        _phoneController.text =
            data['phone']?.toString() ?? '';

        _addressController.text =
            data['address']?.toString() ?? '';
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved details load nahi ho paaye: $error'),
        ),
      );
    }
  }

  if (!mounted) return;

  setState(() {
    selectedIndex = 6;
  });
}
Future<void> getCurrentLocation() async {
  if (_isGettingLocation) return;

  setState(() {
    _isGettingLocation = true;
  });

  try {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception('Please turn on your phone GPS.');
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission not allowed.');
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );

    if (!mounted) return;

    setState(() {
      _customerLatitude = position.latitude;
      _customerLongitude = position.longitude;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Current location captured successfully!'),
      ),
    );
  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Location nahi mil paayi: $error')),
    );
  } finally {
    if (mounted) {
      setState(() {
        _isGettingLocation = false;
      });
    }
  }
}
  Future<void> saveOrder() async {
    if (_isSavingOrder) return;

    if (!_checkoutFormKey.currentState!.validate()) {
      return;
    }

    if (cartCount == 0) {
      return;
    }

    setState(() {
      _isSavingOrder = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('User login is not available. Please restart the app.');
      }

      final orderItems = products
          .where((product) => (cart[product['name']] ?? 0) > 0)
          .map((product) {
        final name = product['name'] as String;
        final quantity = cart[name] ?? 0;
        final price = (product['price'] as num).toInt();

        return {
          'productId': product['id'],
          'name': name,
          'category': product['category'],
          'imageAsset': product['imageAsset'] ?? '',
          'imageUrl': product['imageUrl'] ?? '',
          'emoji': product['emoji'] ?? '🥗',
          'quantity': quantity,
          'pricePerKg': price,
          'subtotal': price * quantity,
        };
      }).toList();
      await FirebaseFirestore.instance
    .collection('users')
    .doc(user.uid)
    .set({
  'name': _customerNameController.text.trim(),
  'phone': _phoneController.text.trim(),
  'address': _addressController.text.trim(),
  'updatedAt': FieldValue.serverTimestamp(),
}, SetOptions(merge: true));
      await FirebaseFirestore.instance.collection('orders').add({
        'userId': user.uid,
        'customerName': _customerNameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
        'latitude': _customerLatitude,
        'longitude': _customerLongitude,
        'items': orderItems,
        'totalAmount': cartTotal,
        'paymentMethod': 'Cash on Delivery',
        'status': 'Pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      setState(() {
        cart.clear();
        selectedIndex = 3;
      
      });

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Order Placed Successfully'),
            content: const Text(
              'Your order has been saved. Thank you for choosing FRESHO!',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('OK'),
              ),
            ],
          );
        },
      );
    } catch (error) {
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Order Could Not Be Placed'),
            content: Text('Please try again. Details: $error'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('OK'),
              ),
            ],
          );
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSavingOrder = false;
        });
      }
    }
  }

  Widget buildCheckoutPage() {
    final checkoutProducts = products.where((product) {
      return (cart[product['name']] ?? 0) > 0;
    }).toList();

    return Form(
      key: _checkoutFormKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    selectedIndex = 5;
                  });
                },
                icon: const Icon(Icons.arrow_back),
              ),
              const Expanded(
                child: Text(
                  'Checkout',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Delivery Details',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _customerNameController,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Customer Name',
              hintText: 'Enter your full name',
              prefixIcon: const Icon(Icons.person_outline, color: green),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter your name';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            decoration: InputDecoration(
              labelText: 'Mobile Number',
              hintText: '10-digit mobile number',
              prefixIcon: const Icon(Icons.phone_outlined, color: green),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              counterText: '',
            ),
            validator: (value) {
              final phone = value?.trim() ?? '';
              if (!RegExp(r'^[0-9]{10}$').hasMatch(phone)) {
                return 'Please enter a valid 10-digit mobile number';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _addressController,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Delivery Address',
              hintText: 'House number, street, area, city, PIN code',
              alignLabelWithHint: true,
              prefixIcon: const Icon(Icons.location_on_outlined, color: green),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            validator: (value) {
              if (value == null || value.trim().length < 10) {
                return 'Please enter your complete delivery address';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),

OutlinedButton.icon(
  onPressed: _isGettingLocation ? null : getCurrentLocation,
  icon: _isGettingLocation
      ? const SizedBox(
          height: 18,
          width: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      : const Icon(Icons.my_location),
  label: Text(
    _isGettingLocation
        ? 'Getting Current Location...'
        : _customerLatitude == null
            ? 'Use Current Location'
            : 'Location Captured',
  ),
  style: OutlinedButton.styleFrom(
    foregroundColor: green,
    padding: const EdgeInsets.symmetric(vertical: 14),
  ),
),

if (_customerLatitude != null && _customerLongitude != null)
  const Padding(
    padding: EdgeInsets.only(top: 6),
    child: Text(
      'Your GPS location is ready to be shared with the delivery rider.',
      style: TextStyle(color: green, fontSize: 12),
    ),
  ),

const SizedBox(height: 22),
          const Text(
            'Order Summary',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Card(
            elevation: 0,
            color: const Color(0xFFF8FAF7),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  ...checkoutProducts.map((product) {
                    final name = product['name'] as String;
                    final quantity = cart[name] ?? 0;
                    final price = (product['price'] as num).toInt();

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          buildProductImage(product, size: 42, emojiSize: 24),
                          const SizedBox(width: 10),
                          Expanded(child: Text('$name × $quantity kg')),
                          Text('₹${price * quantity}'),
                        ],
                      ),
                    );
                  }),
                  const Divider(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Amount',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '₹$cartTotal',
                        style: const TextStyle(
                          color: green,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Payment Method',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Card(
            elevation: 0,
            color: const Color(0xFFEAF5E9),
            child: const ListTile(
              leading: Icon(Icons.payments_outlined, color: green, size: 30),
              title: Text(
                'Cash on Delivery',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('Pay when your order is delivered'),
              trailing: Icon(Icons.check_circle, color: green),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            width: double.infinity,
            child: ElevatedButton(
              onPressed: cartCount == 0 || _isSavingOrder ? null : saveOrder,
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
              ),
              child: Text(
                _isSavingOrder
                    ? 'Placing Order...'
                    : 'Confirm Order • ₹$cartTotal',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Your order will be placed using Cash on Delivery.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  String formatOrderDate(dynamic value) {
    if (value is! Timestamp) {
      return 'Date not available';
    }

    final date = value.toDate();
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$day/$month/$year • $hour:$minute $period';
  }

  Widget buildOrdersPage() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(
        child: Text('Please restart the app and try again.'),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('orders')
          .where('userId', isEqualTo: user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: green),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Orders load nahi ho paaye.\n${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final orders = snapshot.data?.docs.toList() ?? [];

        orders.sort((a, b) {
          final aDate = a.data()['createdAt'];
          final bDate = b.data()['createdAt'];

          final aTime = aDate is Timestamp
              ? aDate.millisecondsSinceEpoch
              : 0;
          final bTime = bDate is Timestamp
              ? bDate.millisecondsSinceEpoch
              : 0;

          return bTime.compareTo(aTime);
        });

        if (orders.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.receipt_long_outlined,
                    size: 75,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'No Orders Yet',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your placed orders will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        selectedIndex = 0;
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: green,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Start Shopping'),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'My Orders',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),
            ...orders.map((order) {
              final data = order.data();
              final items = data['items'] as List<dynamic>? ?? [];
              final total = (data['totalAmount'] as num?) ?? 0;
              final status = data['status']?.toString() ?? 'Pending';
              final orderDate = formatOrderDate(data['createdAt']);

              return Card(
                color: const Color(0xFFF8FAF7),
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFFE5EDE4)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Order Details',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE6F5E9),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              status,
                              style: const TextStyle(
                                color: green,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        orderDate,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                      const Divider(height: 22),
                      ...items.map((item) {
                        final itemMap =
                            Map<String, dynamic>.from(item as Map);
                        final itemName =
                            itemMap['name']?.toString() ?? 'Vegetable';
                        final itemImage = <String, dynamic>{
                          'imageAsset': itemMap['imageAsset'] ?? '',
                          'imageUrl': itemMap['imageUrl'] ?? '',
                          'emoji': itemMap['emoji'] ?? '🥗',
                        };
                        final quantity =
                            (itemMap['quantity'] as num?) ?? 0;
                        final subtotal =
                            (itemMap['subtotal'] as num?) ?? 0;

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              buildProductImage(
                                itemImage,
                                size: 42,
                                emojiSize: 24,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text('$itemName × $quantity kg'),
                              ),
                              Text(
                                '₹$subtotal',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const Divider(height: 22),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Amount',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '₹$total',
                            style: const TextStyle(
                              color: green,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Payment: ${data['paymentMethod'] ?? 'Cash on Delivery'}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Widget buildProfilePage() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('Please restart the app and try again.'));
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: green),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Profile load nahi ho paayi.\n${snapshot.error}'),
            ),
          );
        }

        final data = snapshot.data?.data() ?? <String, dynamic>{};
        final name = data['name']?.toString() ?? '';
        final phone = data['phone']?.toString() ?? '';
        final address = data['address']?.toString() ?? '';

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 8),
            const CircleAvatar(
              radius: 48,
              backgroundColor: Color(0xFFE6F5E9),
              child: Icon(Icons.person, size: 55, color: green),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text(
                name.isEmpty ? 'Welcome to FRESHO' : name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 5),
            const Center(
              child: Text('My Profile', style: TextStyle(color: Colors.grey)),
            ),
            const SizedBox(height: 24),
            Card(
              elevation: 0,
              color: const Color(0xFFF8FAF7),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_outline, color: green),
                    title: const Text('Full Name'),
                    subtitle: Text(name.isEmpty ? 'Not added yet' : name),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.phone_outlined, color: green),
                    title: const Text('Mobile Number'),
                    subtitle: Text(phone.isEmpty ? 'Not added yet' : phone),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.location_on_outlined, color: green),
                    title: const Text('Delivery Address'),
                    subtitle: Text(address.isEmpty ? 'Not added yet' : address),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FreshoEditProfileScreen(
                        initialName: name,
                        initialPhone: phone,
                        initialAddress: address,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit Profile'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
  Widget buildSimplePage(String title, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 65, color: green),
          const SizedBox(height: 15),
          Text(
            title,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Coming Soon',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget page;

    if (selectedIndex == 0) {
      page = buildHomePage();
    } else if (selectedIndex == 1) {
      page = selectedCategory == null
          ? buildCategoriesPage()
          : buildProductsPage();
    } else if (selectedIndex == 2) {
      page = buildSearchPage();
    } else if (selectedIndex == 3) {
      page = buildOrdersPage();
    } else {
      page = buildProfilePage();
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: Builder(
          builder: (drawerContext) => IconButton(
            icon: const Icon(Icons.menu, color: green),
            onPressed: () => Scaffold.of(drawerContext).openDrawer(),
            tooltip: 'Open menu',
          ),
        ),
        title: const Text(
          'FRESHO',
          style: TextStyle(
            color: green,
            fontSize: 24,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: () {
              setState(() {
                selectedIndex = 5;
              });
            },
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.shopping_cart_outlined,
                  color: green,
                  size: 27,
                ),
                if (cartCount > 0)
                  Positioned(
                    right: -8,
                    top: -8,
                    child: CircleAvatar(
                      radius: 9,
                      backgroundColor: Colors.red,
                      child: Text(
                        '$cartCount',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                color: const Color(0xFFE6F5E9),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.eco, color: green, size: 42),
                    SizedBox(height: 10),
                    Text(
                      'FRESHO',
                      style: TextStyle(
                        color: green,
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Fresh Sabzi, Seedha Ghar Tak!',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.help_outline, color: green),
                title: const Text('Help Center'),
                subtitle: const Text('FAQs and help with your orders'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const FreshoHelpCenterScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      body: selectedIndex == 5
          ? buildCartPage()
          : selectedIndex == 6
              ? buildCheckoutPage()
              : page,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex:
            selectedIndex == 5 || selectedIndex == 6 ? 0 : selectedIndex,
        onTap: (index) {
          setState(() {
            selectedIndex = index;
            if (index == 1) {
              selectedCategory = null;
            }
          });
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: green,
        unselectedItemColor: Colors.grey,
        selectedFontSize: 12,
        unselectedFontSize: 12,
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.grid_view_outlined),
            activeIcon: Icon(Icons.grid_view),
            label: 'Categories',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search),
            label: 'Search',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
class FreshoEditProfileScreen extends StatefulWidget {
  final String initialName;
  final String initialPhone;
  final String initialAddress;

  const FreshoEditProfileScreen({
    super.key,
    required this.initialName,
    required this.initialPhone,
    required this.initialAddress,
  });

  @override
  State<FreshoEditProfileScreen> createState() =>
      _FreshoEditProfileScreenState();
}

class _FreshoEditProfileScreenState
    extends State<FreshoEditProfileScreen> {
  static const Color green = Color(0xFF168A45);

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _phoneController = TextEditingController(text: widget.initialPhone);
    _addressController = TextEditingController(text: widget.initialAddress);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User session nahi mila.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile successfully saved!')),
      );

      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profile save nahi ho paayi: $error')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        foregroundColor: green,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Your Details',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 18),

            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Full Name',
                prefixIcon: const Icon(Icons.person_outline, color: green),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().length < 2) {
                  return 'Please enter your name';
                }
                return null;
              },
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              decoration: InputDecoration(
                labelText: 'Mobile Number',
                hintText: '10-digit mobile number',
                counterText: '',
                prefixIcon: const Icon(Icons.phone_outlined, color: green),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (value) {
                if (!RegExp(r'^[0-9]{10}$')
                    .hasMatch(value?.trim() ?? '')) {
                  return 'Enter a valid 10-digit mobile number';
                }
                return null;
              },
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _addressController,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Delivery Address',
                alignLabelWithHint: true,
                prefixIcon:
                    const Icon(Icons.location_on_outlined, color: green),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().length < 10) {
                  return 'Please enter your complete address';
                }
                return null;
              },
            ),

            const SizedBox(height: 24),

            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                ),
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'Save Profile',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class FreshoHelpCenterScreen extends StatelessWidget {
  const FreshoHelpCenterScreen({super.key});

  static const Color green = Color(0xFF168A45);

  // Customer Care numbers: future mein yahin change karna hai.
  static const String callNumber = '9258540569';
  static const String whatsappNumber = '917818815263';

  Future<void> _callCustomerCare(BuildContext context) async {
    final uri = Uri(scheme: 'tel', path: callNumber);

    try {
      if (!await launchUrl(uri)) {
        throw Exception('Dialer open nahi hua.');
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Call option open nahi ho paaya.')),
      );
    }
  }

  Future<void> _openWhatsApp(BuildContext context) async {
    final uri = Uri.parse(
      'https://wa.me/$whatsappNumber?text=${Uri.encodeComponent("Hello FRESHO, mujhe help chahiye.")}',
    );

    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw Exception('WhatsApp open nahi hua.');
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp open nahi ho paaya.')),
      );
    }
  }

  Widget _faq(String question, String answer) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: const Color(0xFFF8FAF7),
      child: ExpansionTile(
        iconColor: green,
        collapsedIconColor: green,
        title: Text(
          question,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(answer),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help Center'),
        foregroundColor: green,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'How can we help you?',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Find answers or contact our customer support team.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 18),

          // Call Customer Care
          Card(
            elevation: 0,
            color: const Color(0xFFEAF5E9),
            child: ListTile(
              contentPadding: const EdgeInsets.all(12),
              leading: const CircleAvatar(
                backgroundColor: green,
                child: Icon(Icons.call, color: Colors.white),
              ),
              title: const Text(
                'Call Customer Care',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text(callNumber),
              trailing: const Icon(Icons.arrow_forward_ios, color: green),
              onTap: () => _callCustomerCare(context),
            ),
          ),

          // WhatsApp Chat
          Card(
            elevation: 0,
            color: const Color(0xFFF0F8F0),
            child: ListTile(
              contentPadding: const EdgeInsets.all(12),
              leading: const CircleAvatar(
                backgroundColor: Color(0xFF25D366),
                child: Icon(Icons.chat, color: Colors.white),
              ),
              title: const Text(
                'Chat on WhatsApp',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text('WhatsApp Customer Support'),
              trailing: const Icon(Icons.arrow_forward_ios, color: green),
              onTap: () => _openWhatsApp(context),
            ),
          ),

          const SizedBox(height: 20),
          const Text(
            'Frequently Asked Questions',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          _faq(
            'How can I place an order?',
            'Choose vegetables from Home or Categories, add them to your cart, then open Cart and confirm your order.',
          ),
          _faq(
            'How can I check my order status?',
            'Open the My Orders tab. Your placed orders and their current status will be shown there.',
          ),
          _faq(
            'Which payment method is available?',
            'Currently, FRESHO supports Cash on Delivery.',
          ),
          _faq(
            'How can I change my profile details?',
            'Open Profile, tap Edit Profile, update your details and tap Save Profile.',
          ),
          _faq(
            'What should I do if my order is not visible?',
            'Check your internet connection and reopen My Orders. If the issue continues, contact FRESHO Customer Care.',
          ),
          _faq(
            'Can I change or cancel an order?',
            'Please contact FRESHO Customer Care for assistance.',
          ),
        ],
      ),
    );
  }
}

class FreshoUpdateGate extends StatefulWidget {
  const FreshoUpdateGate({super.key});

  @override
  State<FreshoUpdateGate> createState() => _FreshoUpdateGateState();
}

class _FreshoUpdateGateState extends State<FreshoUpdateGate> {
  static const Color green = Color(0xFF168A45);

  bool _loading = true;
  bool _mustUpdate = false;
  bool _optionalUpdate = false;
  String _installedVersion = '';
  String _latestVersion = '';
  String _releaseNotes = '';
  String _apkUrl = '';
  bool _downloading = false;
  double _downloadProgress = 0;

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
  }

  int _compareVersions(String first, String second) {
    List<int> parts(String value) {
      final clean = value.trim().split('+').first.split('-').first;
      return clean.split('.').map((part) => int.tryParse(part) ?? 0).toList();
    }

    final a = parts(first);
    final b = parts(second);
    final length = a.length > b.length ? a.length : b.length;

    for (var i = 0; i < length; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (av != bv) return av.compareTo(bv);
    }
    return 0;
  }

  Future<void> _checkForUpdate() async {
    if (mounted) {
      setState(() {
        _loading = true;
      });
    }

    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final config = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('customer_app_update')
          .get()
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      _installedVersion = packageInfo.version;
      final data = config.data();

      if (!config.exists || data == null || data['enabled'] != true) {
        setState(() {
          _mustUpdate = false;
          _optionalUpdate = false;
          _loading = false;
        });
        return;
      }

      _latestVersion = data['latestVersion']?.toString() ?? _installedVersion;
      final minimumVersion =
          data['minimumVersion']?.toString() ?? _installedVersion;
      _apkUrl = data['apkUrl']?.toString().trim() ?? '';
      _releaseNotes = data['releaseNotes']?.toString() ?? '';

      final belowMinimum =
          _compareVersions(_installedVersion, minimumVersion) < 0;
      final updateAvailable =
          _compareVersions(_installedVersion, _latestVersion) < 0;

      setState(() {
        _mustUpdate = belowMinimum;
        _optionalUpdate = !belowMinimum && updateAvailable;
        _loading = false;
      });
    } catch (error) {
      // Temporary network/Firestore failure should not lock customers out.
      // The mandatory gate is applied whenever the server config is reachable.
      if (!mounted) return;
      setState(() {
        _mustUpdate = false;
        _optionalUpdate = false;
        _loading = false;
      });
    }
  }

  Future<void> _openApk() async {
    final uri = Uri.tryParse(_apkUrl);
    if (uri == null || uri.scheme != 'https') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Update download link valid nahi hai.')),
      );
      return;
    }

    if (_downloading) return;

    setState(() {
      _downloading = true;
      _downloadProgress = 0;
    });

    try {
      final directory = await getTemporaryDirectory();
      final apkPath = '${directory.path}${Platform.pathSeparator}fresho_update.apk';
      final apkFile = File(apkPath);
      if (await apkFile.exists()) {
        await apkFile.delete();
      }

      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(minutes: 5),
          followRedirects: true,
          validateStatus: (status) => status != null && status >= 200 && status < 300,
        ),
      );

      await dio.download(
        _apkUrl,
        apkPath,
        onReceiveProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _downloadProgress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0;
          });
        },
        deleteOnError: true,
      );

      if (!await apkFile.exists() || await apkFile.length() == 0) {
        throw Exception('Downloaded APK file is empty.');
      }

      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadProgress = 1;
      });

      // Opens Android's system package installer. The user must confirm install.
      await InstallApk().installApk(apkPath);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Update download/install start nahi ho paaya. Internet check karke dobara try karein. ($error)',
          ),
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: green),
        ),
      );
    }

    if (_mustUpdate || _optionalUpdate) {
      final canDownload = _apkUrl.isNotEmpty;
      return PopScope(
        canPop: !_mustUpdate,
        child: Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.system_update_alt, size: 76, color: green),
                      const SizedBox(height: 18),
                      Text(
                        _mustUpdate ? 'FRESHO Update Required' : 'FRESHO Update Available',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _mustUpdate
                            ? 'App use karne ke liye pehle latest version update karna zaroori hai.'
                            : 'FRESHO ka naya version available hai. Aap chahein to abhi update kar sakte hain.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.black54, height: 1.5),
                      ),
                      const SizedBox(height: 18),
                      Text('Installed version: $_installedVersion'),
                      Text('Latest version: $_latestVersion'),
                      if (_releaseNotes.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(_releaseNotes, textAlign: TextAlign.center),
                      ],
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: canDownload && !_downloading ? _openApk : null,
                          icon: _downloading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.download),
                          label: Text(
                            _downloading
                                ? 'Downloading... ${(_downloadProgress * 100).clamp(0, 100).toStringAsFixed(0)}%'
                                : 'Update FRESHO',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: green,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                      if (_downloading) ...[
                        const SizedBox(height: 14),
                        LinearProgressIndicator(
                          value: _downloadProgress > 0 ? _downloadProgress : null,
                          color: green,
                          backgroundColor: const Color(0xFFEAF7E9),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'FRESHO update download ho raha hai. App band na karein.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                      ],
                      if (!_mustUpdate && !_downloading) ...[
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () => setState(() => _optionalUpdate = false),
                          child: const Text('Later', style: TextStyle(color: green)),
                        ),
                      ],
                      if (_mustUpdate && !canDownload) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Update link configure hone ka intezar karein. Kripya baad mein dobara try karein.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.redAccent, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: _downloading ? null : _checkForUpdate,
                        icon: const Icon(Icons.refresh, color: green),
                        label: const Text('Check Again', style: TextStyle(color: green)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return const FreshoAuthGate();
  }
}

class FreshoAuthGate extends StatelessWidget {
  const FreshoAuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;

        if (user != null && !user.isAnonymous) {
          return const FreshoHomeScreen();
        }

        return const FreshoLoginScreen();
      },
    );
  }
}

class FreshoLoginScreen extends StatefulWidget {
  const FreshoLoginScreen({super.key});

  @override
  State<FreshoLoginScreen> createState() => _FreshoLoginScreenState();
}

class _FreshoLoginScreenState extends State<FreshoLoginScreen> {
  static const Color green = Color(0xFF168A45);

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool isRegister = false;
  bool isLoading = false;
  bool hidePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isLoading = true);

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    try {
      if (isRegister) {
        final currentUser = FirebaseAuth.instance.currentUser;
        final credential = EmailAuthProvider.credential(
          email: email,
          password: password,
        );

        UserCredential result;

        if (currentUser != null && currentUser.isAnonymous) {
          result = await currentUser.linkWithCredential(credential);
        } else {
          result = await FirebaseAuth.instance
              .createUserWithEmailAndPassword(
            email: email,
            password: password,
          );
        }

        await FirebaseFirestore.instance
            .collection('users')
            .doc(result.user!.uid)
            .set({
          'name': _nameController.text.trim(),
          'email': email,
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        if (mounted) {
          showMessage('Account successfully created!');
        }
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (e) {
      String message;

      switch (e.code) {
        case 'email-already-in-use':
          message = 'Ye email pehle se registered hai. Login karein.';
          break;
        case 'weak-password':
          message = 'Password kam se kam 6 characters ka hona chahiye.';
          break;
        case 'invalid-email':
          message = 'Email address sahi nahi hai.';
          break;
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          message = 'Email ya password galat hai.';
          break;
        case 'network-request-failed':
          message = 'Internet connection check karein.';
          break;
        default:
          message = e.message ?? 'Kuch problem hui. Dobara try karein.';
      }

      if (mounted) showMessage(message);
    } catch (e) {
      if (mounted) showMessage('Error: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> forgotPassword() async {
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      showMessage('Pehle apna email address likhein.');
      return;
    }

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);

      if (mounted) {
        showMessage('Password reset link email par bhej diya hai.');
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        showMessage(e.message ?? 'Reset link nahi bheja ja saka.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.eco,
                    size: 75,
                    color: green,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'FRESHO',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: green,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isRegister
                        ? 'Create your account'
                        : 'Welcome Back!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 28),

                  if (isRegister) ...[
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: 'Full Name',
                        prefixIcon: const Icon(Icons.person_outline),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (value) {
                        if (isRegister &&
                            (value == null || value.trim().length < 2)) {
                          return 'Apna naam likhein';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 15),
                  ],

                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email Address',
                      prefixIcon: const Icon(Icons.email_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (value) {
                      if (value == null ||
                          !value.contains('@') ||
                          !value.contains('.')) {
                        return 'Valid email address likhein';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 15),

                  TextFormField(
                    controller: _passwordController,
                    obscureText: hidePassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () {
                          setState(() => hidePassword = !hidePassword);
                        },
                        icon: Icon(
                          hidePassword
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.length < 6) {
                        return 'Password kam se kam 6 characters ka rakhein';
                      }
                      return null;
                    },
                  ),

                  if (!isRegister)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: forgotPassword,
                        child: const Text(
                          'Forgot Password?',
                          style: TextStyle(color: green),
                        ),
                      ),
                    ),

                  const SizedBox(height: 15),

                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: isLoading ? null : submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isLoading
                          ? const CircularProgressIndicator(
                              color: Colors.white,
                            )
                          : Text(
                              isRegister ? 'Create Account' : 'Login',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 15),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        isRegister
                            ? 'Already have an account?'
                            : "Don't have an account?",
                      ),
                      TextButton(
                        onPressed: isLoading
                            ? null
                            : () {
                                setState(() {
                                  isRegister = !isRegister;
                                  _formKey.currentState?.reset();
                                });
                              },
                        child: Text(
                          isRegister ? 'Login' : 'Create Account',
                          style: const TextStyle(
                            color: green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
