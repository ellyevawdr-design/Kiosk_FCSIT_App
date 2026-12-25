import 'dart:math';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:kiosk_fcsit/utils/widgets/cart_favorrite_manager.dart';

import 'payment_success_page.dart';

class QRPaymentPage extends StatefulWidget {
  final String orderNo;
  final String paymentMethod;
  final bool isPickup;

  const QRPaymentPage({
    super.key,
    required this.orderNo,
    required this.paymentMethod,
    required this.isPickup,
  });

  @override
  State<QRPaymentPage> createState() => _QRPaymentPageState();
}

class _QRPaymentPageState extends State<QRPaymentPage> {
  bool isProcessing = false;

  bool get isDuitNow => widget.paymentMethod.toLowerCase().contains('duitnow');

  double _getTotal(CartFavoriteManager manager) {
    double total = 0;

    for (var item in manager.cartItems) {
      final price =
          double.tryParse(
            (item['price'] ?? '0').replaceAll(RegExp(r'[^0-9.]'), ''),
          ) ??
          0;

      total += price;
    }

    return total;
  }

  Future<void> _completePayment() async {
    if (isProcessing) return;

    setState(() {
      isProcessing = true;
    });

    try {
      final manager = CartFavoriteManager.instance;
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in before completing payment.');
      }

      // Preserve the existing order status.
      final String status = widget.isPickup ? 'Prepare' : 'Complete';

      final Map<String, dynamic> orderData = {
        'OrderID': widget.orderNo,
        'Menus': manager.cartItems.map((e) => e['name']).toList(),
        'Total': _getTotal(manager),
        'ReferenceID':
            'REF${Random().nextInt(999999999).toString().padLeft(9, '0')}',
        'TransactionID':
            'TXN${Random().nextInt(999999999).toString().padLeft(9, '0')}',
        'Username': user.displayName ?? 'Guest',
        'PaymentMethod': widget.paymentMethod,
        'Status': status,
        'Date': DateTime.now().toIso8601String(),
      };

      // CR-02: Add simulation details for DuitNow QR only.
      if (isDuitNow) {
        orderData['PaymentStatus'] = 'Paid (Simulated)';
        orderData['PaymentSimulation'] = true;
      }

      await FirebaseFirestore.instance
          .collection('Orders')
          .doc(widget.orderNo)
          .set(orderData);

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentSuccessPage(orderNo: widget.orderNo),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Payment could not be completed: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
          backgroundColor: Colors.red,
        ),
      );

      setState(() {
        isProcessing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final manager = CartFavoriteManager.instance;

    final String pageTitle = isDuitNow
        ? 'DuitNow QR Payment'
        : "Touch 'n Go eWallet Payment";

    return Scaffold(
      appBar: AppBar(title: Text(pageTitle)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Order No: ${widget.orderNo}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),

            const SizedBox(height: 16),

            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 4,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(Icons.qr_code, size: 180, color: Colors.blue),

                    const SizedBox(height: 16),

                    if (isDuitNow) ...[
                      const Text(
                        'DUITNOW QR SIMULATION',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.blue,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'SIMULATION ONLY',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.red,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'This is a demonstration screen. '
                        'The displayed QR icon is not a real scannable QR code. '
                        'No actual bank transaction will occur.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12),
                      ),
                    ] else ...[
                      const Text(
                        "Touch 'n Go Payment Simulation",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    Text(
                      'RM ${_getTotal(manager).toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: isProcessing ? null : _completePayment,
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: isProcessing
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        isDuitNow
                            ? 'Confirm Simulated Payment'
                            : 'Payment Completed',
                        style: const TextStyle(fontSize: 16),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
