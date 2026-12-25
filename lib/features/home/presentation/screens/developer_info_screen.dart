import 'package:material_ui/material_ui.dart';

const _forest = Color(0xFF0B3D2E);
const _emerald = Color(0xFF12A876);
const _cream = Color(0xFFFBF9F3);
const _ink = Color(0xFF1B1C19);
const _mutedInk = Color(0xFF414944);
const _outline = Color(0xFFDCE4DF);
const _mint = Color(0xFFCAFCE5);

class DeveloperInfoScreen extends StatelessWidget {
  const DeveloperInfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                color: _forest,
                padding: EdgeInsets.fromLTRB(
                  12,
                  MediaQuery.paddingOf(context).top + 8,
                  20,
                  18,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.1),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'About the Developer',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: _outline),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x120B3D2E),
                            offset: Offset(0, 6),
                            blurRadius: 14,
                          ),
                        ],
                      ),
                      child: const Column(
                        children: [
                          CircleAvatar(
                            radius: 38,
                            backgroundColor: _mint,
                            child: Text(
                              'EA',
                              style: TextStyle(
                                color: _forest,
                                fontSize: 25,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          SizedBox(height: 14),
                          Text(
                            'Eyuel Adisu',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _forest,
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Flutter Developer',
                            style: TextStyle(
                              color: _emerald,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 14),
                          Text(
                            'Software Engineering graduate from Jigjiga University. I build mobile apps with Flutter.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _mutedInk,
                              fontSize: 13,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Contact',
                      style: TextStyle(
                        color: _forest,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _outline),
                      ),
                      child: const Column(
                        children: [
                          _ContactRow(
                            icon: Icons.phone_outlined,
                            label: 'Phone',
                            value: '+251952414997',
                          ),
                          Divider(height: 1, color: _outline),
                          _ContactRow(
                            icon: Icons.email_outlined,
                            label: 'Email',
                            value: 'eyueladisu463@gmail.com',
                          ),
                          Divider(height: 1, color: _outline),
                          _ContactRow(
                            icon: Icons.code,
                            label: 'GitHub',
                            value: 'github.com/eyueladisu',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: _emerald, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: _mutedInk, fontSize: 11),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  value,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
