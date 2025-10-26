import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../providers/sugar_provider.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

// Widget for pending requests
class PendingRequestsWidget extends StatefulWidget {
  final String uid;
  final ColorScheme colorScheme;
  final TextTheme textTheme;
  final Future<void> Function(String, String, BuildContext) acceptFriendRequest;
  final Future<void> Function(String, String, BuildContext) declineFriendRequest;
  final Set<String> seenRequestKeys;
  final bool initialLoaded;
  final void Function(bool) setInitialLoaded;

  const PendingRequestsWidget({
    super.key,
    required this.uid,
    required this.colorScheme,
    required this.textTheme,
    required this.acceptFriendRequest,
    required this.declineFriendRequest,
    required this.seenRequestKeys,
    required this.initialLoaded,
    required this.setInitialLoaded,
  });

  @override
  State<PendingRequestsWidget> createState() => _PendingRequestsWidgetState();
}

class _PendingRequestsWidgetState extends State<PendingRequestsWidget> {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').doc(widget.uid).snapshots(),
      builder: (ctx, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final doc = snap.data;
        final data = doc?.data() ?? {};
        final requests = List<Map<String, dynamic>>.from(data['incoming_friend_requests'] ?? []);

        // Build a set of keys to detect additions. Key uses from_uid + timestamp.
        final newKeys = <String>{};
        for (final r in requests) {
          final fromUid = r['from_uid']?.toString() ?? '';
          final ts = r['timestamp']?.toString() ?? '';
          newKeys.add('$fromUid|$ts');
        }

        if (!widget.initialLoaded) {
          if (requests.isNotEmpty) {
            final count = requests.length;
            final text = count == 1 ? 'You have 1 pending friend request' : 'You have $count pending friend requests';
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 4)));
            });
          }
          widget.seenRequestKeys.addAll(newKeys);
          widget.setInitialLoaded(true);
        } else {
          final added = newKeys.difference(widget.seenRequestKeys);
          if (added.isNotEmpty) {
            final who = requests.where((r) => added.contains('${r['from_uid']}|${r['timestamp']}')).map((r) => r['from_email'] ?? r['from_uid']).take(3).toList();
            final text = who.length == 1 ? '${who.first} sent you a friend request' : '${who.length} new friend requests';
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 4)));
            });
            widget.seenRequestKeys.addAll(added);
          }
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: widget.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Pending requests', style: widget.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: widget.colorScheme.onSurface)),
              const SizedBox(height: 8),
              if (requests.isEmpty)
                Text('No pending requests', style: widget.textTheme.bodyMedium?.copyWith(color: widget.colorScheme.onSurface.withOpacity(0.7)))
              else
                Column(
                  children: requests.map((r) {
                    final fromEmail = r['from_email'] ?? 'User';
                    final fromUid = r['from_uid'];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: widget.colorScheme.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: widget.colorScheme.surface.withOpacity(0.6)),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: Text('${fromEmail} sent you a request${r['from_streak'] != null ? ' — Streak: ${r['from_streak']}d' : ''}', style: widget.textTheme.bodyMedium?.copyWith(color: widget.colorScheme.onSurface))),
                          IconButton(
                            icon: const Icon(Icons.check, color: Colors.green),
                            onPressed: () async {
                              await widget.acceptFriendRequest(widget.uid, fromUid, ctx);
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.red),
                            onPressed: () async {
                              await widget.declineFriendRequest(widget.uid, fromUid, ctx);
                            },
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        );
      },
    );
  }
}

// Widget for friends list
class FriendsListWidget extends StatelessWidget {
  final String uid;
  final ColorScheme colorScheme;
  final TextTheme textTheme;
  final Future<void> Function(String, String, BuildContext) removeFriend;

  const FriendsListWidget({
    super.key,
    required this.uid,
    required this.colorScheme,
    required this.textTheme,
    required this.removeFriend,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
      builder: (ctx, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final doc = snap.data;
        final data = doc?.data() ?? {};
        final friends = List<String>.from(data['friends'] ?? []);

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Friends', style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.onSurface)),
              const SizedBox(height: 8),
              if (friends.isEmpty)
                Text('No friends yet', style: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface.withOpacity(0.7)))
              else
                Column(
                  children: friends.map((fUid) {
                    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      future: FirebaseFirestore.instance.collection('users').doc(fUid).get(),
                      builder: (c, s) {
                        if (!s.hasData) return const SizedBox.shrink();
                        final d = s.data;
                        final email = d?.data()?['email'] ?? fUid;
                        final streakVal = (d?.data()?['current_streak'] as num?)?.toInt() ?? 0;
                        // Render a small streak indicator: active (fire icon + number)
                        // or inactive (grey fire with 0). Using an Icon allows us to
                        // tint the fire color to match the theme.
                        Widget streakIndicator() {
                          if (streakVal > 0) {
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.local_fire_department, size: 16, color: Colors.deepOrangeAccent),
                                const SizedBox(width: 6),
                                Text('$streakVal', style: textTheme.bodySmall?.copyWith(color: colorScheme.onSurface.withOpacity(0.9), fontWeight: FontWeight.bold)),
                              ],
                            );
                          }
                          // zero streak: show grey/“extinguished” fire and a 0 label
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('0', style: textTheme.bodySmall?.copyWith(color: colorScheme.onSurface.withOpacity(0.6))),
                              const SizedBox(width: 6),
                              Icon(Icons.local_fire_department, size: 16, color: colorScheme.onSurface.withOpacity(0.45)),
                            ],
                          );
                        }

                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(email, style: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface)),
                          subtitle: streakIndicator(),
                          trailing: IconButton(
                            icon: const Icon(Icons.person_remove, color: Colors.red),
                            onPressed: () async {
                              await removeFriend(uid, fUid, ctx);
                            },
                          ),
                        );
                      },
                    );
                  }).toList(),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FriendsScreenState extends State<FriendsScreen> {
  // track previously seen incoming request keys so we can notify on new ones
  final Set<String> _seenRequestKeys = {};
  bool _initialLoaded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colorScheme = theme.colorScheme;
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: colorScheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Friends',
          style: textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: colorScheme.onBackground,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Info card
              Container(
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(18),
                margin: const EdgeInsets.only(bottom: 18),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: colorScheme.primary,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hi there!',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'What can you do with friends on Elevate?',
                            style: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // (Carbs UI moved to Home screen)

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'My Friends',
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onBackground,
                      ),
                    ),
                  ),
                  // persistent badge showing pending incoming requests
                  if (uid != null)
                    StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
                      builder: (ctx, snap) {
                        if (!snap.hasData) return const SizedBox.shrink();
                        final data = snap.data?.data() ?? {};
                        final requests = List<Map<String, dynamic>>.from(data['incoming_friend_requests'] ?? []);
                        if (kDebugMode) debugPrint('Badge stream for $uid: ${requests.length} requests');
                        if (requests.isEmpty) return const SizedBox.shrink();
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text('${requests.length} pending', style: textTheme.bodySmall?.copyWith(color: colorScheme.primary)),
                        );
                      },
                    ),
                ],
              ),

              const SizedBox(height: 12),

              // Add Friend button
              Center(
                child: ElevatedButton.icon(
                  onPressed: () => _showAddFriendDialog(context),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add Friends'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colorScheme.primary,
                    foregroundColor: colorScheme.onPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

              // debug buttons removed for production

              const SizedBox(height: 12),

              // Incoming friend requests (persistent area)
              if (uid != null)
                PendingRequestsWidget(
                  uid: uid,
                  colorScheme: colorScheme,
                  textTheme: textTheme,
                  acceptFriendRequest: _acceptFriendRequest,
                  declineFriendRequest: _declineFriendRequest,
                  seenRequestKeys: _seenRequestKeys,
                  initialLoaded: _initialLoaded,
                  setInitialLoaded: (v) => _initialLoaded = v,
                ),

              const SizedBox(height: 12),

              // Friends list
              if (uid != null)
                FriendsListWidget(
                  uid: uid,
                  colorScheme: colorScheme,
                  textTheme: textTheme,
                  removeFriend: _removeFriend,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddFriendDialog(BuildContext context) async {
    final controller = TextEditingController();
    final result = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Friend'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Enter your friend\'s email or user id to add them.'),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              decoration: const InputDecoration(labelText: 'Email or UID'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty) return;
    await _addFriend(result, context);
  }

  Future<void> _addFriend(String idOrEmail, BuildContext ctx) async {
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    final myEmail = FirebaseAuth.instance.currentUser?.email ?? '';
    if (myUid == null) {
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Not signed in')));
      return;
    }

    try {
      // Try to resolve idOrEmail to a target user doc
      String? targetUid;
      if (idOrEmail.contains('@')) {
        final q = await FirebaseFirestore.instance.collection('users').where('email', isEqualTo: idOrEmail).limit(1).get();
        if (q.docs.isNotEmpty) targetUid = q.docs.first.id;
      } else {
        // maybe a UID
        final doc = await FirebaseFirestore.instance.collection('users').doc(idOrEmail).get();
        if (doc.exists) targetUid = doc.id;
      }

      if (targetUid == null) {
        if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
          content: Text('User not found. Make sure the UID/email is from this project and the user has completed signup (their profile doc may not exist).'),
          duration: Duration(seconds: 5),
        ));
        return;
      }

      if (targetUid == myUid) {
        if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Cannot add yourself')));
        return;
      }

      // Add a friend request to target user's incoming_friend_requests
      final targetRef = FirebaseFirestore.instance.collection('users').doc(targetUid);
  // Use client timestamp here; FieldValue.serverTimestamp() is not allowed
  // inside arrayUnion in some runtime implementations.
      // include sender's current streak so recipient can see it on the request card
      int fromStreak = 0;
      try {
        fromStreak = context.read<SugarProvider>().currentStreak;
      } catch (_) {}
      final req = {
        'from_uid': myUid,
        'from_email': myEmail,
        'from_streak': fromStreak,
        'timestamp': Timestamp.now()
      };
      // Prefer update() so we avoid creating the doc accidentally; fall back to set(merge:true)
      try {
        await targetRef.update({'incoming_friend_requests': FieldValue.arrayUnion([req])});
      } catch (e) {
        // If update failed (doc might not exist), use set(merge:true)
        await targetRef.set({'incoming_friend_requests': FieldValue.arrayUnion([req])}, SetOptions(merge: true));
      }

      // Debug: confirm the write completed by re-reading the document from server
      try {
        final fresh = await targetRef.get();
        debugPrint('After write, target doc data: ${fresh.data()}');
        debugPrint('After write, incoming_friend_requests: ${fresh.data()?['incoming_friend_requests']}');
      } catch (e) {
        debugPrint('Failed to read back target doc after write: $e');
      }

      // Debug: confirm the write completed (local)
      debugPrint('Friend request written to $targetUid: $req');

      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Friend request sent')));
    } catch (e, st) {
      // Print detailed error to console for easier diagnosis
      debugPrint('Failed to send friend request: $e');
      debugPrint('$st');
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Failed to send friend request: ${e.toString()}')));
      }
    }
  }

  Future<void> _acceptFriendRequest(String myUid, String fromUid, BuildContext ctx) async {
    try {
      final userRef = FirebaseFirestore.instance.collection('users').doc(myUid);
      final fromRef = FirebaseFirestore.instance.collection('users').doc(fromUid);

      final batch = FirebaseFirestore.instance.batch();

      // Add each other to friends arrays
      batch.set(userRef, {
        'friends': FieldValue.arrayUnion([fromUid])
      }, SetOptions(merge: true));
      batch.set(fromRef, {
        'friends': FieldValue.arrayUnion([myUid])
      }, SetOptions(merge: true));

      // Remove incoming request from my doc
      final removeReq = {'from_uid': fromUid};
      // We can't arrayRemove partial maps easily, so fetch and update
      final mySnap = await userRef.get();
      final myData = mySnap.data() ?? {};
      final requests = List<Map<String, dynamic>>.from(myData['incoming_friend_requests'] ?? []);
      final remaining = requests.where((r) => r['from_uid'] != fromUid).toList();
      batch.set(userRef, {'incoming_friend_requests': remaining}, SetOptions(merge: true));

      await batch.commit();
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Friend added')));
    } catch (e, st) {
      debugPrint('Failed to accept friend: $e');
      debugPrint('$st');
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Failed to accept friend: ${e.toString()}')));
    }
  }

  Future<void> _declineFriendRequest(String myUid, String fromUid, BuildContext ctx) async {
    try {
      final userRef = FirebaseFirestore.instance.collection('users').doc(myUid);
      final mySnap = await userRef.get();
      final myData = mySnap.data() ?? {};
      final requests = List<Map<String, dynamic>>.from(myData['incoming_friend_requests'] ?? []);
      final remaining = requests.where((r) => r['from_uid'] != fromUid).toList();
      await userRef.set({'incoming_friend_requests': remaining}, SetOptions(merge: true));
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Friend request declined')));
    } catch (e, st) {
      debugPrint('Failed to decline friend request: $e');
      debugPrint('$st');
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Failed to decline request: ${e.toString()}')));
    }
  }

  // Debug helper: list user docs (uid + email) and print to console
  Future<void> _dumpUsers(BuildContext ctx) async {
    try {
      final q = await FirebaseFirestore.instance.collection('users').get();
      final docs = q.docs;
      debugPrint('Found ${docs.length} users:');
      for (final d in docs) {
        final data = d.data();
        debugPrint('- ${d.id} -> ${data['email'] ?? '<no email>'}');
      }
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Found ${docs.length} users (see console)')));
    } catch (e, st) {
      debugPrint('Failed to dump users: $e');
      debugPrint('$st');
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Failed to list users: ${e.toString()}')));
    }
  }

  Future<void> _removeFriend(String myUid, String friendUid, BuildContext ctx) async {
    try {
      final userRef = FirebaseFirestore.instance.collection('users').doc(myUid);
      final friendRef = FirebaseFirestore.instance.collection('users').doc(friendUid);
      final batch = FirebaseFirestore.instance.batch();
      // fetch current lists and write back without the friendUid
      final mySnap = await userRef.get();
      final myData = mySnap.data() ?? {};
      final myFriends = List<String>.from(myData['friends'] ?? []);
      final updatedMine = myFriends.where((f) => f != friendUid).toList();
      batch.set(userRef, {'friends': updatedMine}, SetOptions(merge: true));

      final friendSnap = await friendRef.get();
      final friendData = friendSnap.data() ?? {};
      final theirFriends = List<String>.from(friendData['friends'] ?? []);
      final updatedTheirs = theirFriends.where((f) => f != myUid).toList();
      batch.set(friendRef, {'friends': updatedTheirs}, SetOptions(merge: true));

      await batch.commit();
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Friend removed')));
    } catch (e, st) {
      debugPrint('Failed to remove friend: $e');
      debugPrint('$st');
      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Failed to remove friend: ${e.toString()}')));
    }
  }
}
