import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/baust_constants.dart';
import 'demo_auth_service.dart';
import 'demo_config.dart';

/// Clean UI section rendered on Login Screen for One-Click Demo Access
class DemoLoginSection extends ConsumerStatefulWidget {
  const DemoLoginSection({super.key});

  @override
  ConsumerState<DemoLoginSection> createState() => _DemoLoginSectionState();
}

class _DemoLoginSectionState extends ConsumerState<DemoLoginSection> {
  final DemoAuthService _demoAuthService = DemoAuthService();
  DemoRole? _loadingRole;

  Future<void> _handleDemoLogin(DemoRole role) async {
    if (_loadingRole != null) return;

    setState(() => _loadingRole = role);

    try {
      final profile = await _demoAuthService.loginAsDemoRole(role, ref);
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: BaustColors.successGreen,
          duration: const Duration(seconds: 3),
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Logged in as ${profile.displayName} (${profile.role.toUpperCase()})'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: BaustColors.emergencyRed,
          content: Text('Demo login notice: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _loadingRole = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!DemoConfig.kEnableDemoLogin) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 24, bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BaustColors.primaryArmyGreen.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: BaustColors.primaryArmyGreen.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Badge & Title
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: BaustColors.primaryArmyGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.science_outlined, size: 14, color: BaustColors.primaryArmyGreen),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'PEER QA & EVALUATION ACCESS',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                            color: BaustColors.primaryArmyGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'One-Click Demo Login (All 4 Roles)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: BaustColors.textDark,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Select any institutional role to enter with full features and simulated campus data:',
            style: TextStyle(fontSize: 12, color: BaustColors.textMuted),
          ),
          const SizedBox(height: 14),

          // 4 Demo Role Action Cards
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth > 500;
              final buttons = [
                _buildRoleCard(
                  role: DemoRole.student,
                  title: 'Student Portal',
                  subtitle: 'Distress SOS, History, Blood Bank',
                  icon: Icons.school_outlined,
                  color: BaustColors.primaryArmyGreen,
                ),
                _buildRoleCard(
                  role: DemoRole.doctor,
                  title: 'Medical Officer (Doctor)',
                  subtitle: 'Patient Lookup, Allergies, Rx Issuing',
                  icon: Icons.medical_services_outlined,
                  color: const Color(0xFF0F766E),
                ),
                _buildRoleCard(
                  role: DemoRole.pharmacist,
                  title: 'Dispensary & Pharmacy',
                  subtitle: 'Drug Inventory, Stock (±), Check-Ins',
                  icon: Icons.local_pharmacy_outlined,
                  color: const Color(0xFFD97706),
                ),
                _buildRoleCard(
                  role: DemoRole.admin,
                  title: 'Super Administrator',
                  subtitle: 'System Hierarchy, Elevated Portals',
                  icon: Icons.admin_panel_settings_outlined,
                  color: const Color(0xFF4338CA),
                ),
              ];

              if (isWide) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: buttons[0]),
                        const SizedBox(width: 10),
                        Expanded(child: buttons[1]),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: buttons[2]),
                        const SizedBox(width: 10),
                        Expanded(child: buttons[3]),
                      ],
                    ),
                  ],
                );
              }

              return Column(
                children: [
                  buttons[0],
                  const SizedBox(height: 8),
                  buttons[1],
                  const SizedBox(height: 8),
                  buttons[2],
                  const SizedBox(height: 8),
                  buttons[3],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRoleCard({
    required DemoRole role,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    final isLoading = _loadingRole == role;
    final isAnyLoading = _loadingRole != null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isAnyLoading ? null : () => _handleDemoLogin(role),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: isLoading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: color),
                      )
                    : Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 10, color: BaustColors.textMuted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios, size: 12, color: color.withValues(alpha: 0.5)),
            ],
          ),
        ),
      ),
    );
  }
}
