import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/festival_models.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';
import 'festival_banner_image.dart';

class DigitalPassSheet extends StatelessWidget {
  const DigitalPassSheet({
    super.key,
    required this.ticket,
    required this.festival,
  });

  final UserTicket ticket;
  final Festival festival;

  static Future<void> show(
    BuildContext context, {
    required UserTicket ticket,
    required Festival festival,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DigitalPassSheet(ticket: ticket, festival: festival),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final fest = festival;
    final displayDates = fest.id == ticket.festivalId ? fest.dates : ticket.dates;
    final displayName = fest.id == ticket.festivalId ? fest.name : ticket.festivalName;

    return Container(
      height: MediaQuery.of(context).size.height * 0.90,
      decoration: BoxDecoration(
        color: isDark ? ArcadeStyle.background : ArcadeStyle.daylightBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border.all(
          color: const Color(0xFF7C3AED).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          // Header Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7C3AED), Color(0xFFFF2E93)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.confirmation_number_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Official Digital Pass',
                      style: ArcadeStyle.pixel(
                        fontSize: 12,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(
                    Icons.close_rounded,
                    color: isDark ? Colors.white70 : const Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Ticket Body
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              children: [
                // Top Visual Header Card
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [fest.primaryColor, fest.secondaryColor],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: fest.primaryColor.withValues(alpha: 0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      if (fest.bannerImagePath != null)
                        Positioned.fill(
                          child: buildFestivalBannerImage(fest.bannerImagePath, fit: BoxFit.cover),
                        ),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: fest.bannerImagePath != null
                              ? LinearGradient(
                                  colors: [
                                    Colors.black.withValues(alpha: 0.8),
                                    Colors.black.withValues(alpha: 0.4),
                                  ],
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                )
                              : null,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  displayDates,
                                  style: ArcadeStyle.pixel(
                                    fontSize: 11,
                                    color: ArcadeStyle.yellow,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: (isDark ? ArcadeStyle.cyan : ArcadeStyle.yellow).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: isDark ? ArcadeStyle.cyan : ArcadeStyle.yellow,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    ticket.ticketId,
                                    style: ArcadeStyle.pixel(
                                      fontSize: 9,
                                      color: isDark ? ArcadeStyle.cyan : ArcadeStyle.yellow,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              displayName,
                              style: ArcadeStyle.pixel(
                                fontSize: 15,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Large Central Permanent Scannable Gate QR Code Section
                Center(
                  child: PixelCard(
                    strokeColor: isDark ? ArcadeStyle.magentaHot : ArcadeStyle.daylightMagenta,
                    strokeWidth: 2.2,
                    fillColor: Colors.transparent,
                    stepSize: 6.0,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: (isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan)
                                    .withValues(alpha: 0.25),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: QrImageView(
                            data: ticket.qrPayload,
                            version: QrVersions.auto,
                            size: 196,
                            backgroundColor: Colors.white,
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: Color(0xFF0F172A),
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          ticket.checkedInAt != null
                              ? 'CHECKED IN AT GATE'
                              : 'PERMANENT GATE QR PASS',
                          style: ArcadeStyle.pixel(
                            fontSize: 10,
                            color: ticket.checkedInAt != null
                                ? (isDark ? ArcadeStyle.green : ArcadeStyle.daylightGreen)
                                : (isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Attendee Details
                PixelCard(
                  strokeColor: (isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightTicketYellow).withValues(alpha: 0.65),
                  strokeWidth: 1.5,
                  fillColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Name',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: isDark ? Colors.white70 : const Color(0xFF64748B),
                            ),
                          ),
                          Flexible(
                            child: Text(
                              ticket.ownerName,
                              style: ArcadeStyle.pixel(
                                fontSize: 10,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 18, color: isDark ? Colors.white12 : const Color(0xFFCBD5E1)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Shuttle Pass',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: isDark ? Colors.white70 : const Color(0xFF64748B),
                            ),
                          ),
                          Text(
                            ticket.includesFreeShuttlePass ? 'Yes' : 'No',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: ticket.includesFreeShuttlePass ? ArcadeStyle.green : Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 18, color: isDark ? Colors.white12 : const Color(0xFFCBD5E1)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Reusable Cup',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: isDark ? Colors.white70 : const Color(0xFF64748B),
                            ),
                          ),
                          Text(
                            ticket.reusableCupTokenIncluded ? '1' : '0',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Venue & Location Details Section at Bottom (Clickable to open Maps)
                PixelCard(
                  strokeColor: ArcadeStyle.magenta.withValues(alpha: 0.6),
                  strokeWidth: 1.5,
                  fillColor: Colors.transparent,
                  padding: const EdgeInsets.all(16),
                  onTap: () async {
                    final query = Uri.encodeComponent('${fest.name}, ${fest.venueAddress}, ${fest.city}');
                    final appleMapsUrl = Uri.parse('https://maps.apple.com/?q=$query');
                    final googleMapsUrl = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
                    if (await canLaunchUrl(appleMapsUrl)) {
                      await launchUrl(appleMapsUrl, mode: LaunchMode.externalApplication);
                    } else if (await canLaunchUrl(googleMapsUrl)) {
                      await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
                    }
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.location_on_rounded, color: ArcadeStyle.magentaHot, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'Venue & Location',
                                style: ArcadeStyle.pixel(
                                  fontSize: 11,
                                  color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: ArcadeStyle.magenta.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: ArcadeStyle.magenta, width: 1),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Maps',
                                  style: ArcadeStyle.pixel(
                                    fontSize: 8,
                                    color: isDark ? ArcadeStyle.magentaHot : ArcadeStyle.daylightMagenta,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Icon(
                                  Icons.open_in_new_rounded,
                                  size: 10,
                                  color: isDark ? ArcadeStyle.magentaHot : ArcadeStyle.daylightMagenta,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        fest.venueAddress,
                        style: TextStyle(
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${fest.city} • ${fest.publicTransportInfo}',
                        style: TextStyle(
                          color: isDark ? Colors.white60 : const Color(0xFF64748B),
                          fontSize: 12,
                        ),
                      ),
                    ],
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
