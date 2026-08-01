import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../widgets/glass_box.dart';
import 'main_navigation.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}
class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
  bool isLogin = true, loading = false;
  bool _showPassword = false;

  Future<void> _handleAuth() async {
    if (_email.text.isEmpty || _pass.text.isEmpty) return;
    setState(() => loading = true);
    try {
      if (isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
      } else {
        UserCredential u = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
        await FirebaseDatabase.instance.ref("users/${u.user!.uid}").set({"name": _name.text.trim(), "email": _email.text.trim()});
      }
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: Colors.redAccent));
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(30),
          child: GlassBox(
            child: Column(
              children: [
                Text(isLogin ? "Login" : "Register", style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 30),
                if (!isLogin) ...[_field(_name, "Full Name", Icons.person), const SizedBox(height: 15)],
                _field(_email, "Email", Icons.email),
                const SizedBox(height: 15),
                _field(_pass, "Password", Icons.lock, isPass: true),
                const SizedBox(height: 30),
                loading ? const CircularProgressIndicator(color: Color(0xFF00C2B2)) : Container(
                  width: double.infinity, height: 55,
                  decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF00C2B2), Color(0xFF00998D)]), borderRadius: BorderRadius.circular(15)),
                  child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent), onPressed: _handleAuth, child: Text(isLogin ? "LOGIN" : "SIGN UP", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                ),
                TextButton(onPressed: () => setState(() => isLogin = !isLogin), child: Text(isLogin ? "Create account" : "Back to Login", style: const TextStyle(color: Colors.white70))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String h, IconData i, {bool isPass = false}) => TextField(
      controller: c,
      obscureText: isPass ? !_showPassword : false,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
          hintText: h,
          hintStyle: const TextStyle(color: Colors.white54),
          prefixIcon: Icon(i, color: Colors.white70),
          suffixIcon: isPass ? IconButton(
            icon: Icon(_showPassword ? Icons.visibility : Icons.visibility_off, color: Colors.white70),
            onPressed: () => setState(() => _showPassword = !_showPassword),
          ) : null,
          filled: true,
          fillColor: Colors.white10,
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Color(0xFF00C2B2), width: 1.5)),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)
      )
  );
}
