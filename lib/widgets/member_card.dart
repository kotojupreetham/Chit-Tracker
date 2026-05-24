import 'package:flutter/material.dart';

class MemberCard extends StatefulWidget {
  final Map<String, dynamic> member;
  final List<String> months;
  final String activeMonth;
  final Function(String month) onTogglePayment;
  final VoidCallback onDelete;
  final VoidCallback onDownload;

  const MemberCard({
    super.key,
    required this.member,
    required this.months,
    required this.activeMonth,
    required this.onTogglePayment,
    required this.onDelete,
    required this.onDownload,
  });

  @override
  State<MemberCard> createState() => _MemberCardState();
}

class _MemberCardState extends State<MemberCard> {
  bool _isExpanded = false;
  bool _isHovering = false;

  @override
  Widget build(BuildContext context) {
    Map payments = widget.member["payments"] ?? {};
    bool currentMonthPaid = payments[widget.activeMonth] ?? false;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovering = true),
      onExit: (_) => setState(() => _isHovering = false),
      child: AnimatedScale(
        scale: _isHovering ? 1.01 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.only(bottom: 12),
          child: Card(
            elevation: _isHovering ? 3 : 0,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() => _isExpanded = !_isExpanded),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header row — always visible
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.green.shade100,
                          child: Text(
                            widget.member["name"][0].toUpperCase(),
                            style: TextStyle(
                              color: Colors.green.shade800,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.member["name"],
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.member["phone"],
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Current month status chip — always visible
                        _currentMonthChip(currentMonthPaid),
                        const SizedBox(width: 8),
                        Icon(
                          _isExpanded
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          color: Colors.grey.shade400,
                        ),
                      ],
                    ),

                    // Expanded content
                    AnimatedCrossFade(
                      firstChild: const SizedBox.shrink(),
                      secondChild: _expandedContent(payments),
                      crossFadeState: _isExpanded
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      duration: const Duration(milliseconds: 250),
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

  Widget _currentMonthChip(bool isPaid) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isPaid ? Colors.green.shade50 : Colors.red.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isPaid ? Colors.green : Colors.red,
          width: 1.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPaid ? Icons.check_circle : Icons.schedule,
            size: 14,
            color: isPaid ? Colors.green : Colors.red,
          ),
          const SizedBox(width: 4),
          Text(
            isPaid ? "Paid" : "Pending",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isPaid ? Colors.green.shade700 : Colors.red.shade700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _expandedContent(Map payments) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Divider(color: Colors.grey.shade200, height: 1),
        const SizedBox(height: 16),

        // Payment history label
        Text(
          "Payment History",
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade500,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),

        // Month chips
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: widget.months.map((month) {
            bool isPaid = payments[month] ?? false;
            bool isActive = month == widget.activeMonth;

            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => widget.onTogglePayment(month),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isPaid
                      ? Colors.green.shade100
                      : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(14),
                  border: isActive
                      ? Border.all(
                          color: isPaid ? Colors.green.shade700 : Colors.red.shade700,
                          width: 2,
                        )
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      month,
                      style: TextStyle(
                        fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                        fontSize: isActive ? 14 : 13,
                        color: isPaid
                            ? Colors.green.shade800
                            : Colors.red.shade700,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      isPaid ? Icons.check_circle : Icons.cancel,
                      size: 16,
                      color: isPaid ? Colors.green : Colors.red,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 16),

        // Action buttons
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton.icon(
              onPressed: widget.onDownload,
              icon: const Icon(Icons.download, size: 18),
              label: const Text("PDF"),
              style: TextButton.styleFrom(
                foregroundColor: Colors.green.shade700,
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: widget.onDelete,
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text("Delete"),
              style: TextButton.styleFrom(
                foregroundColor: Colors.red.shade400,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
