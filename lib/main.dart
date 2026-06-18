import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';

void main() {
  runApp(const MyApp());
}

class CampusItem {
  final String title;
  final String date;
  final String content;

  CampusItem({required this.title, required this.date, required this.content});

  factory CampusItem.fromJson(Map<String, dynamic> json) {
    return CampusItem(
      title: json['title'] ?? '',
      date: json['date'] ?? '',
      content: json['content'] ?? '',
    );
  }
}

class SearchResultItem {
  final String category;
  final CampusItem item;
  final IconData icon;
  final Color color;

  SearchResultItem({
    required this.category,
    required this.item,
    required this.icon,
    required this.color,
  });
}

class ChatMessage {
  final String text;
  final bool isUser;

  ChatMessage({required this.text, required this.isUser});
}

Future<Map<String, dynamic>> loadJsonData() async {
  final jsonString = await rootBundle.loadString(
    'assets/data/campus_data.json',
  );
  return json.decode(jsonString);
}

bool isValidStudentAccount(String account) {
  return RegExp(r'^stu\d{9}@school\.tw$').hasMatch(account);
}

bool isValidTeacherAccount(String account) {
  return RegExp(r'^tea\d{7}@school\.tw$').hasMatch(account);
}

bool isStrongPassword(String password) {
  return RegExp(
    r'^(?=.*[A-Za-z])(?=.*\d)(?=.*[@$!%*#?&]).{8,}$',
  ).hasMatch(password);
}

InputDecoration inputDecoration(
  String label,
  IconData icon, {
  String? hint,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: Icon(icon),
    suffixIcon: suffixIcon,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
  );
}

Widget mainButton(String text, VoidCallback onPressed) {
  return SizedBox(
    width: double.infinity,
    height: 50,
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF4A90E2),
        foregroundColor: Colors.white,
      ),
      child: Text(text, style: const TextStyle(fontSize: 17)),
    ),
  );
}

List<SearchResultItem> buildSearchItems(
  Map<String, dynamic> data,
  String role,
) {
  final List<SearchResultItem> all = [];

  void addCategory(String category, IconData icon, Color color) {
    final list = ((data[category] ?? []) as List)
        .map((e) => CampusItem.fromJson(e))
        .toList();

    for (final item in list) {
      all.add(
        SearchResultItem(
          category: category,
          item: item,
          icon: icon,
          color: color,
        ),
      );
    }
  }

  if (role != '訪客') {
    addCategory('公告', Icons.campaign, const Color(0xFF5B8FF9));
    addCategory('行事曆', Icons.calendar_month, const Color(0xFF61DDAA));
    addCategory('系所公告', Icons.apartment, const Color(0xFF8E44AD));
  }

  addCategory('活動', Icons.celebration, const Color(0xFFF6BD16));

  if (role == '教師') {
    addCategory('教務資訊', Icons.menu_book, const Color(0xFFE8684A));
  }

  return all;
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Campus Info',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
      ),
      home: const LoginPage(),
    );
  }
}

/* =========================
   登入 / 註冊共用卡片
========================= */

class AuthCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const AuthCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          width: 410,
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(blurRadius: 20, color: Colors.black.withOpacity(0.08)),
            ],
          ),
          child: Column(
            children: [
              const Icon(Icons.school, size: 68, color: Color(0xFF4A90E2)),
              const SizedBox(height: 14),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(subtitle, style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 24),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/* =========================
   登入頁
========================= */

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final accountController = TextEditingController();
  final passwordController = TextEditingController();

  String selectedRole = '學生';
  String errorMessage = '';
  bool hidePassword = true;

  Future<void> login() async {
    final prefs = await SharedPreferences.getInstance();

    final account = accountController.text.trim();
    final password = passwordController.text.trim();

    if (account.isEmpty || password.isEmpty) {
      setState(() => errorMessage = '請輸入帳號與密碼');
      return;
    }

    if (selectedRole == '學生' && !isValidStudentAccount(account)) {
      setState(() => errorMessage = '學生帳號格式需為 stu + 9位學號 + @school.tw');
      return;
    }

    if (selectedRole == '教師' && !isValidTeacherAccount(account)) {
      setState(() => errorMessage = '教師帳號格式需為 tea + 7位教師編號 + @school.tw');
      return;
    }

    final savedPassword = prefs.getString('${account}_password');
    final savedRole = prefs.getString('${account}_role');

    final isLocked = prefs.getBool('${account}_locked') ?? false;
    final failCount = prefs.getInt('${account}_fail_count') ?? 0;

    if (isLocked) {
      setState(() => errorMessage = '此帳號已被鎖定，請使用忘記密碼重設密碼');
      return;
    }

    if (savedPassword == null) {
      setState(() => errorMessage = '查無此帳號，請先註冊');
      return;
    }

    if (savedRole != selectedRole) {
      setState(() => errorMessage = '身份選擇錯誤');
      return;
    }

    if (savedPassword != password) {
      final newFailCount = failCount + 1;
      await prefs.setInt('${account}_fail_count', newFailCount);

      if (newFailCount >= 3) {
        await prefs.setBool('${account}_locked', true);
        setState(() {
          errorMessage = '密碼錯誤已達 3 次，帳號已鎖定';
        });
      } else {
        final remaining = 3 - newFailCount;
        setState(() {
          errorMessage = '密碼錯誤，剩餘 $remaining 次機會';
        });
      }

      return;
    }

    await prefs.setInt('${account}_fail_count', 0);
    await prefs.setBool('${account}_locked', false);

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => MainNavigationPage(role: selectedRole)),
    );
  }

  void guestLogin() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainNavigationPage(role: '訪客')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuthCard(
        title: '校園資訊整合平台',
        subtitle: '請登入系統',
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              value: selectedRole,
              decoration: inputDecoration('身份', Icons.badge),
              items: const [
                DropdownMenuItem(value: '學生', child: Text('學生')),
                DropdownMenuItem(value: '教師', child: Text('教師')),
              ],
              onChanged: (value) {
                setState(() {
                  selectedRole = value!;
                  errorMessage = '';
                });
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: accountController,
              decoration: inputDecoration(
                '帳號',
                Icons.person,
                hint: selectedRole == '學生'
                    ? '例如：stu110123456@school.tw'
                    : '例如：tea2025001@school.tw',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              decoration: inputDecoration(
                '密碼',
                Icons.lock,
                suffixIcon: IconButton(
                  icon: Icon(
                    hidePassword ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () {
                    setState(() => hidePassword = !hidePassword);
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (errorMessage.isNotEmpty)
              Text(errorMessage, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 20),
            mainButton('登入', login),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  child: const Text('註冊帳號'),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const RegisterPage()),
                    );
                  },
                ),
                TextButton(
                  child: const Text('忘記密碼'),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ForgotPasswordPage(),
                      ),
                    );
                  },
                ),
              ],
            ),
            TextButton.icon(
              onPressed: guestLogin,
              icon: const Icon(Icons.visibility),
              label: const Text('以訪客身份進入'),
            ),
          ],
        ),
      ),
    );
  }
}

/* =========================
   註冊頁
========================= */

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final accountController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final answerController = TextEditingController();

  String selectedRole = '學生';
  String message = '';
  bool isSuccess = false;
  bool hidePassword = true;
  bool hideConfirmPassword = true;

  Future<void> register() async {
    final prefs = await SharedPreferences.getInstance();

    final account = accountController.text.trim();
    final password = passwordController.text.trim();
    final confirmPassword = confirmPasswordController.text.trim();
    final answer = answerController.text.trim();

    if (account.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty ||
        answer.isEmpty) {
      setState(() {
        isSuccess = false;
        message = '請完整填寫所有欄位';
      });
      return;
    }

    if (selectedRole == '學生' && !isValidStudentAccount(account)) {
      setState(() {
        isSuccess = false;
        message = '學生帳號格式需為 stu + 9位學號 + @school.tw';
      });
      return;
    }

    if (selectedRole == '教師' && !isValidTeacherAccount(account)) {
      setState(() {
        isSuccess = false;
        message = '教師帳號格式需為 tea + 7位教師編號 + @school.tw';
      });
      return;
    }

    if (!isStrongPassword(password)) {
      setState(() {
        isSuccess = false;
        message = '密碼需至少8碼，並包含英文、數字與特殊符號';
      });
      return;
    }

    if (password != confirmPassword) {
      setState(() {
        isSuccess = false;
        message = '兩次輸入的密碼不一致';
      });
      return;
    }

    if (prefs.getString('${account}_password') != null) {
      setState(() {
        isSuccess = false;
        message = '此帳號已經註冊過';
      });
      return;
    }

    await prefs.setString('${account}_password', password);
    await prefs.setString('${account}_role', selectedRole);
    await prefs.setString('${account}_answer', answer);

    setState(() {
      isSuccess = true;
      message = '註冊成功，請返回登入';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuthCard(
        title: '註冊帳號',
        subtitle: '建立學生或教師帳號',
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              value: selectedRole,
              decoration: inputDecoration('身份', Icons.badge),
              items: const [
                DropdownMenuItem(value: '學生', child: Text('學生')),
                DropdownMenuItem(value: '教師', child: Text('教師')),
              ],
              onChanged: (value) {
                setState(() {
                  selectedRole = value!;
                  message = '';
                });
              },
            ),
            const SizedBox(height: 14),
            TextField(
              controller: accountController,
              decoration: inputDecoration(
                '帳號',
                Icons.person_add,
                hint: selectedRole == '學生'
                    ? 'stu110123456@school.tw'
                    : 'tea2025001@school.tw',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              decoration: inputDecoration(
                '設定密碼',
                Icons.lock,
                suffixIcon: IconButton(
                  icon: Icon(
                    hidePassword ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () {
                    setState(() => hidePassword = !hidePassword);
                  },
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '密碼需至少8碼，包含英文、數字與特殊符號\n特殊符號可使用：@ \$ ! % * # ? &',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: confirmPasswordController,
              obscureText: hideConfirmPassword,
              decoration: inputDecoration(
                '確認密碼',
                Icons.lock_outline,
                suffixIcon: IconButton(
                  icon: Icon(
                    hideConfirmPassword
                        ? Icons.visibility_off
                        : Icons.visibility,
                  ),
                  onPressed: () {
                    setState(() {
                      hideConfirmPassword = !hideConfirmPassword;
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: answerController,
              decoration: inputDecoration(
                '安全問題答案',
                Icons.security,
                hint: '例如：學號或教師編號後三碼',
              ),
            ),
            const SizedBox(height: 14),
            if (message.isNotEmpty)
              Text(
                message,
                style: TextStyle(color: isSuccess ? Colors.green : Colors.red),
              ),
            const SizedBox(height: 18),
            mainButton('註冊', register),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('返回登入'),
            ),
          ],
        ),
      ),
    );
  }
}

/* =========================
   忘記密碼頁
========================= */

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final accountController = TextEditingController();
  final answerController = TextEditingController();
  final newPasswordController = TextEditingController();

  String message = '';
  bool isSuccess = false;
  bool hideNewPassword = true;

  Future<void> resetPassword() async {
    final prefs = await SharedPreferences.getInstance();

    final account = accountController.text.trim();
    final answer = answerController.text.trim();
    final newPassword = newPasswordController.text.trim();

    if (account.isEmpty || answer.isEmpty || newPassword.isEmpty) {
      setState(() {
        isSuccess = false;
        message = '請完整填寫所有欄位';
      });
      return;
    }

    final savedAnswer = prefs.getString('${account}_answer');

    if (savedAnswer == null) {
      setState(() {
        isSuccess = false;
        message = '查無此帳號';
      });
      return;
    }

    if (savedAnswer != answer) {
      setState(() {
        isSuccess = false;
        message = '安全問題答案錯誤';
      });
      return;
    }

    if (!isStrongPassword(newPassword)) {
      setState(() {
        isSuccess = false;
        message = '新密碼需至少8碼，並包含英文、數字與特殊符號';
      });
      return;
    }

    await prefs.setString('${account}_password', newPassword);
    await prefs.setInt('${account}_fail_count', 0);
    await prefs.setBool('${account}_locked', false);

    setState(() {
      isSuccess = true;
      message = '密碼重設成功，請返回登入';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuthCard(
        title: '忘記密碼',
        subtitle: '透過安全問題重設密碼',
        child: Column(
          children: [
            TextField(
              controller: accountController,
              decoration: inputDecoration(
                '帳號',
                Icons.person,
                hint: 'stu110123456@school.tw / tea2025001@school.tw',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: answerController,
              decoration: inputDecoration(
                '安全問題答案',
                Icons.security,
                hint: '例如：學號或教師編號後三碼',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: newPasswordController,
              obscureText: hideNewPassword,
              decoration: inputDecoration(
                '新密碼',
                Icons.lock_reset,
                suffixIcon: IconButton(
                  icon: Icon(
                    hideNewPassword ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () {
                    setState(() => hideNewPassword = !hideNewPassword);
                  },
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '新密碼需至少8碼，包含英文、數字與特殊符號\n特殊符號可使用：@ \$ ! % * # ? &',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
            const SizedBox(height: 14),
            if (message.isNotEmpty)
              Text(
                message,
                style: TextStyle(color: isSuccess ? Colors.green : Colors.red),
              ),
            const SizedBox(height: 18),
            mainButton('重設密碼', resetPassword),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('返回登入'),
            ),
          ],
        ),
      ),
    );
  }
}

/* =========================
   主畫面
========================= */

class MainNavigationPage extends StatefulWidget {
  final String role;

  const MainNavigationPage({super.key, required this.role});

  @override
  State<MainNavigationPage> createState() => _MainNavigationPageState();
}

class _MainNavigationPageState extends State<MainNavigationPage> {
  int selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: loadJsonData(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final data = snapshot.data!;

        final pages = <Widget>[HomePage(role: widget.role, data: data)];

        final navItems = <NavigationDestination>[
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: '首頁',
          ),
        ];

        if (widget.role != '訪客') {
          pages.addAll([
            SearchListPage(
              title: '公告',
              icon: Icons.campaign,
              color: const Color(0xFF5B8FF9),
              items: ((data['公告'] ?? []) as List)
                  .map((e) => CampusItem.fromJson(e))
                  .toList(),
            ),
            CalendarPage(
              events: ((data['行事曆'] ?? []) as List)
                  .map((e) => CampusItem.fromJson(e))
                  .toList(),
            ),
            SearchListPage(
              title: '系所公告',
              icon: Icons.apartment,
              color: const Color(0xFF8E44AD),
              items: ((data['系所公告'] ?? []) as List)
                  .map((e) => CampusItem.fromJson(e))
                  .toList(),
            ),
          ]);

          navItems.addAll([
            const NavigationDestination(
              icon: Icon(Icons.campaign_outlined),
              selectedIcon: Icon(Icons.campaign),
              label: '公告',
            ),
            const NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: '行事曆',
            ),
            const NavigationDestination(
              icon: Icon(Icons.apartment_outlined),
              selectedIcon: Icon(Icons.apartment),
              label: '系所',
            ),
          ]);
        }

        pages.add(
          SearchListPage(
            title: '活動',
            icon: Icons.celebration,
            color: const Color(0xFFF6BD16),
            items: ((data['活動'] ?? []) as List)
                .map((e) => CampusItem.fromJson(e))
                .toList(),
          ),
        );

        navItems.add(
          const NavigationDestination(
            icon: Icon(Icons.celebration_outlined),
            selectedIcon: Icon(Icons.celebration),
            label: '活動',
          ),
        );

        if (widget.role == '教師') {
          pages.add(
            SearchListPage(
              title: '教務資訊',
              icon: Icons.menu_book,
              color: const Color(0xFFE8684A),
              items: ((data['教務資訊'] ?? []) as List)
                  .map((e) => CampusItem.fromJson(e))
                  .toList(),
            ),
          );

          navItems.add(
            const NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: '教務',
            ),
          );
        }
        pages.add(AIAssistantPage(data: data, role: widget.role));

        navItems.add(
          const NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy),
            label: 'AI助理',
          ),
        );
        pages.add(GlobalSearchPage(data: data, role: widget.role));

        navItems.add(
          const NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: '搜尋',
          ),
        );

        if (selectedIndex >= pages.length) {
          selectedIndex = 0;
        }

        return Scaffold(
          body: pages[selectedIndex],
          bottomNavigationBar: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: (index) {
              setState(() => selectedIndex = index);
            },
            destinations: navItems,
          ),
        );
      },
    );
  }
}

/* =========================
   首頁
========================= */

class HomePage extends StatelessWidget {
  final String role;
  final Map<String, dynamic> data;

  const HomePage({super.key, required this.role, required this.data});

  List<CampusItem> upcomingEvents() {
    final now = DateTime.now();
    final end = now.add(const Duration(days: 7));

    final items = ((data['行事曆'] ?? []) as List)
        .map((e) => CampusItem.fromJson(e))
        .toList();

    return items.where((item) {
      try {
        final date = DateTime.parse(item.date);
        return date.isAfter(now.subtract(const Duration(days: 1))) &&
            date.isBefore(end.add(const Duration(days: 1)));
      } catch (_) {
        return false;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final announcements = ((data['公告'] ?? []) as List)
        .map((e) => CampusItem.fromJson(e))
        .toList();

    final upcoming = upcomingEvents();

    return Scaffold(
      appBar: AppBar(
        title: const Text('校園資訊平台'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const LoginPage()),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                colors: [Color(0xFF4A90E2), Color(0xFF6A5AE0)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.school, color: Colors.white, size: 42),
                const SizedBox(height: 12),
                Text(
                  '${role}您好',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  role == '訪客' ? '目前可瀏覽公開活動資訊' : '歡迎使用校園資訊整合系統',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const Text(
            '即將到來提醒',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (upcoming.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.event_available),
                title: Text('未來 7 天內沒有行事曆事項'),
              ),
            )
          else
            ...upcoming.map(
              (item) => Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.notifications_active,
                    color: Colors.orange,
                  ),
                  title: Text(item.title),
                  subtitle: Text(item.date),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => DetailPage(item: item)),
                    );
                  },
                ),
              ),
            ),
          const SizedBox(height: 24),
          const Text(
            '最新公告',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...announcements
              .take(3)
              .map(
                (item) => Card(
                  child: ListTile(
                    title: Text(item.title),
                    subtitle: Text(item.date),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DetailPage(item: item),
                        ),
                      );
                    },
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/* =========================
   AI 校園助理：聊天版
========================= */

/* =========================
   AI 校園助理：本地搜尋版
========================= */

/* =========================
   AI 校園助理：本地搜尋 + 聊天紀錄版
========================= */

/* =========================
   AI 校園助理：UI 美化版
========================= */

class AIAssistantPage extends StatefulWidget {
  final Map<String, dynamic> data;
  final String role;

  const AIAssistantPage({super.key, required this.data, required this.role});

  @override
  State<AIAssistantPage> createState() => _AIAssistantPageState();
}

class _AIAssistantPageState extends State<AIAssistantPage> {
  final TextEditingController questionController = TextEditingController();
  final ScrollController scrollController = ScrollController();

  final List<ChatMessage> messages = [];

  @override
  void initState() {
    super.initState();
    loadChatHistory();
  }

  Future<void> loadChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final savedMessages = prefs.getStringList('ai_chat_history_${widget.role}');

    if (savedMessages == null || savedMessages.isEmpty) {
      messages.add(
        ChatMessage(
          text: '你好，我是 NKUST AI 校園助理。\n\n我可以幫你查詢公告、活動、行事曆、系所公告與教務資訊。',
          isUser: false,
        ),
      );
    } else {
      messages.addAll(
        savedMessages.map((msg) {
          final data = jsonDecode(msg);
          return ChatMessage(text: data['text'], isUser: data['isUser']);
        }),
      );
    }

    setState(() {});
  }

  Future<void> saveChatHistory() async {
    final prefs = await SharedPreferences.getInstance();

    final savedMessages = messages.map((msg) {
      return jsonEncode({'text': msg.text, 'isUser': msg.isUser});
    }).toList();

    await prefs.setStringList('ai_chat_history_${widget.role}', savedMessages);
  }

  Future<void> clearChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('ai_chat_history_${widget.role}');

    setState(() {
      messages.clear();
      messages.add(
        ChatMessage(
          text: '聊天紀錄已清除。\n\n你好，我是 NKUST AI 校園助理，可以幫你查詢校園資訊。',
          isUser: false,
        ),
      );
    });

    await saveChatHistory();
  }

  void sendMessage() {
    final question = questionController.text.trim();

    if (question.isEmpty) return;

    final answer = generateAnswer(question);

    setState(() {
      messages.add(ChatMessage(text: question, isUser: true));
      messages.add(ChatMessage(text: answer, isUser: false));
      questionController.clear();
    });

    saveChatHistory();
    scrollToBottom();
  }

  void scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 200), () {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String generateAnswer(String question) {
    final allItems = buildSearchItems(widget.data, widget.role);

    if (widget.role == '訪客') {
      if (question.contains('公告') ||
          question.contains('行事曆') ||
          question.contains('系所') ||
          question.contains('教務')) {
        return '你目前是訪客身份，只能查詢公開活動資訊。\n\n如果要查看公告、行事曆、系所公告或教務資訊，請使用學生或教師帳號登入。';
      }
    }

    String q = question
        .replaceAll('？', '')
        .replaceAll('?', '')
        .replaceAll('請問', '')
        .replaceAll('什麼時候', '')
        .replaceAll('有哪些', '')
        .replaceAll('有什麼', '')
        .replaceAll('最近', '')
        .replaceAll('近期', '')
        .replaceAll('最新', '')
        .trim();

    if (question.contains('清除') || question.contains('刪除紀錄')) {
      clearChatHistory();
      return '我已經幫你清除聊天紀錄。';
    }

    if (question.contains('最近') ||
        question.contains('近期') ||
        question.contains('最新')) {
      final recentResults = allItems.take(5).toList();

      if (recentResults.isEmpty) {
        return '目前沒有找到近期校園資訊。';
      }

      final buffer = StringBuffer();
      buffer.writeln('以下是我幫你整理的近期校園資訊：\n');

      for (int i = 0; i < recentResults.length; i++) {
        final r = recentResults[i];
        buffer.writeln('${i + 1}.【${r.category}】${r.item.title}');
        buffer.writeln('日期：${r.item.date}');
        buffer.writeln('');
      }

      return buffer.toString();
    }

    if (question.contains('活動')) {
      final activityItems = allItems
          .where((r) => r.category.contains('活動'))
          .take(5)
          .toList();

      if (activityItems.isEmpty) {
        return '目前沒有找到活動相關資料。';
      }

      final buffer = StringBuffer();
      buffer.writeln('我找到以下活動資訊：\n');

      for (int i = 0; i < activityItems.length; i++) {
        final r = activityItems[i];
        buffer.writeln('${i + 1}. ${r.item.title}');
        buffer.writeln('日期：${r.item.date}');
        buffer.writeln('內容：${shortText(r.item.content)}');
        buffer.writeln('');
      }

      return buffer.toString();
    }

    if (question.contains('公告')) {
      final announcementItems = allItems
          .where((r) => r.category.contains('公告'))
          .take(5)
          .toList();

      if (announcementItems.isEmpty) {
        return '目前沒有找到公告相關資料。';
      }

      final buffer = StringBuffer();
      buffer.writeln('我找到以下公告資訊：\n');

      for (int i = 0; i < announcementItems.length; i++) {
        final r = announcementItems[i];
        buffer.writeln('${i + 1}.【${r.category}】${r.item.title}');
        buffer.writeln('日期：${r.item.date}');
        buffer.writeln('內容：${shortText(r.item.content)}');
        buffer.writeln('');
      }

      return buffer.toString();
    }

    if (question.contains('行事曆') ||
        question.contains('日期') ||
        question.contains('什麼時候')) {
      final calendarItems = allItems
          .where((r) => r.category.contains('行事曆'))
          .take(5)
          .toList();

      if (calendarItems.isEmpty) {
        return '目前沒有找到行事曆相關資料。';
      }

      final buffer = StringBuffer();
      buffer.writeln('我找到以下行事曆資訊：\n');

      for (int i = 0; i < calendarItems.length; i++) {
        final r = calendarItems[i];
        buffer.writeln('${i + 1}. ${r.item.title}');
        buffer.writeln('日期：${r.item.date}');
        buffer.writeln('內容：${shortText(r.item.content)}');
        buffer.writeln('');
      }

      return buffer.toString();
    }

    if (q.isEmpty) {
      q = question.trim();
    }

    final keywords = q
        .split(RegExp(r'\s+'))
        .where((word) => word.trim().isNotEmpty)
        .toList();

    final results = allItems
        .where((result) {
          final item = result.item;
          final text =
              '${result.category} ${item.title} ${item.date} ${item.content}';

          return text.contains(q) ||
              keywords.any((keyword) => text.contains(keyword)) ||
              q.contains(result.category);
        })
        .take(5)
        .toList();

    if (results.isEmpty) {
      return '目前沒有找到與「$question」相關的資料。\n\n你可以改用較短的關鍵字，例如：\n活動、公告、行事曆、系所公告、期中考、期末考、選課。';
    }

    final buffer = StringBuffer();
    buffer.writeln('我找到以下相關資訊：\n');

    for (int i = 0; i < results.length; i++) {
      final r = results[i];

      buffer.writeln('${i + 1}.【${r.category}】${r.item.title}');
      buffer.writeln('日期：${r.item.date}');
      buffer.writeln('內容：${shortText(r.item.content)}');
      buffer.writeln('');
    }

    return buffer.toString();
  }

  String shortText(String text) {
    if (text.length > 90) {
      return '${text.substring(0, 90)}...';
    }
    return text;
  }

  Widget buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF4A90E2), Color(0xFF6A5AE0)],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(26),
          bottomRight: Radius.circular(26),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.smart_toy, color: Colors.white, size: 34),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'NKUST AI 校園助理',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.role}模式｜公告、活動、行事曆快速查詢',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildMessageBubble(ChatMessage message) {
    return Align(
      alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Row(
        mainAxisAlignment: message.isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!message.isUser)
            const CircleAvatar(
              radius: 16,
              backgroundColor: Color(0xFF4A90E2),
              child: Icon(Icons.smart_toy, color: Colors.white, size: 18),
            ),
          if (!message.isUser) const SizedBox(width: 8),
          Flexible(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 7),
              padding: const EdgeInsets.all(14),
              constraints: const BoxConstraints(maxWidth: 340),
              decoration: BoxDecoration(
                color: message.isUser ? const Color(0xFF4A90E2) : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: message.isUser
                      ? const Radius.circular(20)
                      : const Radius.circular(4),
                  bottomRight: message.isUser
                      ? const Radius.circular(4)
                      : const Radius.circular(20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Text(
                message.text,
                style: TextStyle(
                  color: message.isUser ? Colors.white : Colors.black87,
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
            ),
          ),
          if (message.isUser) const SizedBox(width: 8),
          if (message.isUser)
            const CircleAvatar(
              radius: 16,
              backgroundColor: Color(0xFF6A5AE0),
              child: Icon(Icons.person, color: Colors.white, size: 18),
            ),
        ],
      ),
    );
  }

  Widget quickQuestionButton(String text, IconData icon) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: const Color(0xFF4A90E2)),
      label: Text(text),
      backgroundColor: const Color(0xFFEAF3FF),
      side: BorderSide.none,
      labelStyle: const TextStyle(
        color: Color(0xFF2F5F9F),
        fontWeight: FontWeight.w600,
      ),
      onPressed: () {
        questionController.text = text;
        sendMessage();
      },
    );
  }

  Widget buildQuickQuestions() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '熱門問題',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              quickQuestionButton('最近有什麼活動？', Icons.celebration),
              quickQuestionButton('行事曆有哪些？', Icons.calendar_month),
              quickQuestionButton('有什麼公告？', Icons.campaign),
              quickQuestionButton('系所公告', Icons.apartment),
              quickQuestionButton('期中考', Icons.edit_note),
              quickQuestionButton('選課資訊', Icons.school),
              if (widget.role == '教師')
                quickQuestionButton('教務資訊', Icons.menu_book),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: questionController,
              decoration: InputDecoration(
                hintText: '輸入問題，例如：期末考什麼時候？',
                filled: true,
                fillColor: const Color(0xFFF5F7FB),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
              ),
              onSubmitted: (_) => sendMessage(),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF4A90E2), Color(0xFF6A5AE0)],
              ),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white),
              onPressed: sendMessage,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    questionController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('AI 校園助理'),
        backgroundColor: const Color(0xFF4A90E2),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: '清除聊天紀錄',
            icon: const Icon(Icons.delete_outline),
            onPressed: clearChatHistory,
          ),
        ],
      ),
      body: Column(
        children: [
          buildHeader(),
          buildQuickQuestions(),
          Expanded(
            child: messages.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      return buildMessageBubble(messages[index]);
                    },
                  ),
          ),
          buildInputBar(),
        ],
      ),
    );
  }
}

/* =========================
   分類列表頁
========================= */

class SearchListPage extends StatefulWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<CampusItem> items;

  const SearchListPage({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.items,
  });

  @override
  State<SearchListPage> createState() => _SearchListPageState();
}

class _SearchListPageState extends State<SearchListPage> {
  String search = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.items.where((item) {
      return item.title.contains(search) ||
          item.content.contains(search) ||
          item.date.contains(search);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: widget.color,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: TextField(
              decoration: InputDecoration(
                hintText: '搜尋${widget.title}內容',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (value) {
                setState(() => search = value.trim());
              },
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('找不到符合的資料'))
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final item = filtered[i];

                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: widget.color.withOpacity(0.15),
                            child: Icon(widget.icon, color: widget.color),
                          ),
                          title: Text(item.title),
                          subtitle: Text(item.date),
                          trailing: const Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DetailPage(item: item),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/* =========================
   全站搜尋
========================= */

class GlobalSearchPage extends StatefulWidget {
  final Map<String, dynamic> data;
  final String role;

  const GlobalSearchPage({super.key, required this.data, required this.role});

  @override
  State<GlobalSearchPage> createState() => _GlobalSearchPageState();
}

class _GlobalSearchPageState extends State<GlobalSearchPage> {
  String keyword = '';

  @override
  Widget build(BuildContext context) {
    final allItems = buildSearchItems(widget.data, widget.role);

    final results = keyword.isEmpty
        ? <SearchResultItem>[]
        : allItems.where((result) {
            final item = result.item;
            return item.title.contains(keyword) ||
                item.content.contains(keyword) ||
                item.date.contains(keyword) ||
                result.category.contains(keyword);
          }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('全站搜尋'),
        backgroundColor: const Color(0xFF4A90E2),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: TextField(
              decoration: InputDecoration(
                hintText: '輸入關鍵字，例如：活動、期中、選課',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (value) {
                setState(() {
                  keyword = value.trim();
                });
              },
            ),
          ),
          Expanded(
            child: keyword.isEmpty
                ? const Center(child: Text('請輸入關鍵字開始搜尋'))
                : results.isEmpty
                ? const Center(child: Text('找不到符合的資料'))
                : ListView.builder(
                    itemCount: results.length,
                    itemBuilder: (_, index) {
                      final result = results[index];
                      final item = result.item;

                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: result.color.withOpacity(0.15),
                            child: Icon(result.icon, color: result.color),
                          ),
                          title: Text(item.title),
                          subtitle: Text('${result.category}｜${item.date}'),
                          trailing: const Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DetailPage(item: item),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/* =========================
   月曆行事曆
========================= */

class CalendarPage extends StatefulWidget {
  final List<CampusItem> events;

  const CalendarPage({super.key, required this.events});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  DateTime focusedDay = DateTime.now();
  DateTime? selectedDay;

  List<CampusItem> getEventsForDay(DateTime day) {
    return widget.events.where((event) {
      try {
        final eventDate = DateTime.parse(event.date);
        return eventDate.year == day.year &&
            eventDate.month == day.month &&
            eventDate.day == day.day;
      } catch (_) {
        return false;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final events = selectedDay == null
        ? <CampusItem>[]
        : getEventsForDay(selectedDay!);

    return Scaffold(
      appBar: AppBar(
        title: const Text('校園行事曆'),
        backgroundColor: const Color(0xFF61DDAA),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(12),
            child: TableCalendar<CampusItem>(
              firstDay: DateTime(2024, 1, 1),
              lastDay: DateTime(2030, 12, 31),
              focusedDay: focusedDay,
              selectedDayPredicate: (day) {
                return isSameDay(selectedDay, day);
              },
              onDaySelected: (selected, focused) {
                setState(() {
                  selectedDay = selected;
                  focusedDay = focused;
                });
              },
              eventLoader: getEventsForDay,
              calendarStyle: const CalendarStyle(
                todayDecoration: BoxDecoration(
                  color: Color(0xFF61DDAA),
                  shape: BoxShape.circle,
                ),
                selectedDecoration: BoxDecoration(
                  color: Color(0xFF2E8B72),
                  shape: BoxShape.circle,
                ),
                markerDecoration: BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                ),
              ),
              headerStyle: const HeaderStyle(
                formatButtonVisible: false,
                titleCentered: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                selectedDay == null
                    ? '請選擇日期'
                    : '${selectedDay!.year}-${selectedDay!.month.toString().padLeft(2, '0')}-${selectedDay!.day.toString().padLeft(2, '0')} 的事項',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          Expanded(
            child: events.isEmpty
                ? const Center(
                    child: Text('此日期沒有行事曆事項', style: TextStyle(fontSize: 18)),
                  )
                : ListView.builder(
                    itemCount: events.length,
                    itemBuilder: (_, index) {
                      final item = events[index];

                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: ListTile(
                          leading: const Icon(
                            Icons.event,
                            color: Color(0xFF2E8B72),
                          ),
                          title: Text(item.title),
                          subtitle: Text(item.content),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DetailPage(item: item),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/* =========================
   詳細內容頁
========================= */

class DetailPage extends StatelessWidget {
  final CampusItem item;

  const DetailPage({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('詳細內容')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ListView(
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(item.date, style: const TextStyle(color: Colors.grey)),
                const Divider(height: 30),
                Text(
                  item.content,
                  style: const TextStyle(fontSize: 17, height: 1.8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
