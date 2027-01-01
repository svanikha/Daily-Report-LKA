import 'package:flutter/material.dart';

import '../theme.dart';

/// Header Tema Burgundy 2027: logo di kiri atas, judul, baris kedua emas, Ollie kambing di kanan.
/// Cukup satu per layar.
class HeaderBurgundy extends StatelessWidget {
  final String judul;
  final String sub;
  final double tinggi;
  const HeaderBurgundy({super.key, required this.judul, required this.sub, this.tinggi = 132});

  @override
  Widget build(BuildContext context) {
    final besar = tinggi > 150;
    return Container(
      height: tinggi,
      margin: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(gradient: gradasiHeader, borderRadius: BorderRadius.circular(22)),
      child: LayoutBuilder(builder: (context, c) {
        // Lampion hanya tampil jika tidak menutupi logo (HP sempit: disembunyikan).
        final logo = besar ? 16.0 : 13.0;
        final muat = c.maxWidth - tinggi * 1.12 > 18 + logo * 9.7 + 8;
        return Stack(children: [
        Positioned(
            left: -24, bottom: -14, child: Opacity(opacity: 0.18, child: Image.asset('assets/tema/awan.png', width: tinggi * 1.1))),
        if (muat) Positioned(right: tinggi * 0.86, top: -6, child: Image.asset('assets/tema/lampion.png', height: tinggi * 0.36)),
        Positioned(right: 10, top: 8, bottom: 6, child: Image.asset('assets/tema/ollie.png', fit: BoxFit.contain)),
        Positioned(
          left: 18,
          top: 16,
          bottom: 14,
          right: tinggi * 0.86,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Image.asset('assets/tema/logo.png', height: logo),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(judul,
                    style: TextStyle(color: teksTerang, fontSize: besar ? 28 : 24, height: 1.1, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                Text(sub,
                    style: TextStyle(color: emasTerang, fontSize: besar ? 20 : 22, height: 1.15, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
              ]),
            ),
          ]),
        ),
        ]);
      }),
    );
  }
}
