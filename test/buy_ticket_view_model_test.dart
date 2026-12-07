import 'package:clubship/event_ticket/buy_ticket_view_model.dart';
import 'package:clubship/repository/ticket_repository.dart';
import 'package:clubship/repository/users_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/fixtures.dart';

SupabaseClient _offlineClient() =>
    SupabaseClient('https://example.supabase.co', 'anon-key');

ButTicketViewModel _makeNotifier({
  int guestlist = 3,
  int registered = 0,
  double menPrice = 1000,
  double womenPrice = 500,
}) {
  final client = _offlineClient();
  final notifier = ButTicketViewModel(
    userRepository: UserRepository(client),
    ticketRepository: TicketRepository(client),
  );
  notifier.setEvent(
      fakeEvent(guestlist: guestlist, registeredGuestlist: registered));
  notifier.setPrice(menPrice: menPrice, womenPrice: womenPrice);
  return notifier;
}

void main() {
  group('setEvent / setPrice', () {
    test('resets counts and computes remaining guestlist', () {
      final n = _makeNotifier(guestlist: 5, registered: 2);
      expect(n.state.loading, isFalse);
      expect(n.state.eventId, 'event-1');
      expect(n.state.availableGuestlist, 3);
      expect(n.state.maleTicketCount, 0);
      expect(n.state.femaleTicketCount, 0);
      expect(n.state.totalPrice, 0);
      expect(n.state.menTicketPrice, 1000);
      expect(n.state.womenTicketPrice, 500);
    });
  });

  group('male tickets', () {
    test('each ticket adds the men price', () {
      final n = _makeNotifier();
      n.incrementMaleTickets();
      n.incrementMaleTickets();
      expect(n.state.maleTicketCount, 2);
      expect(n.state.totalPrice, 2000);
    });

    test('male tickets never consume the guestlist', () {
      final n = _makeNotifier(guestlist: 3);
      n.incrementMaleTickets();
      expect(n.state.availableGuestlist, 3);
    });

    test('decrement lowers the price and trims attendee names', () {
      final n = _makeNotifier();
      n.incrementMaleTickets();
      n.incrementMaleTickets();
      n.updateMaleAttendeeName(0, 'Ken');
      n.updateMaleAttendeeName(1, 'Taro');
      n.decrementMaleTickets();
      expect(n.state.maleTicketCount, 1);
      expect(n.state.totalPrice, 1000);
      expect(n.state.maleAttendee, ['Ken']);
    });

    test('decrement at zero does not go negative', () {
      final n = _makeNotifier();
      n.decrementMaleTickets();
      expect(n.state.maleTicketCount, 0);
      expect(n.state.totalPrice, 0);
    });
  });

  group('female tickets and guestlist', () {
    test('first tickets use the guestlist and are free', () {
      final n = _makeNotifier(guestlist: 3);
      n.incrementFemaleTickets();
      expect(n.state.femaleTicketCount, 1);
      expect(n.state.availableGuestlist, 2);
      expect(n.state.totalPrice, 0);
    });

    test('documented scenario: guestlist runs out, then tickets are paid', () {
      final n = _makeNotifier(guestlist: 3);
      n.incrementFemaleTickets(); // free
      n.incrementMaleTickets(); // 1000
      n.incrementFemaleTickets(); // free
      n.incrementFemaleTickets(); // free, guestlist now 0
      expect(n.state.availableGuestlist, 0);
      expect(n.state.totalPrice, 1000);
      n.incrementFemaleTickets(); // paid 500
      expect(n.state.femaleTicketCount, 4);
      expect(n.state.totalPrice, 1500);
    });

    test('free women tickets are capped at the guestlist when price is 0', () {
      final n = _makeNotifier(guestlist: 1, womenPrice: 0);
      n.incrementFemaleTickets();
      n.incrementFemaleTickets();
      expect(n.state.femaleTicketCount, 1);
    });

    test('with no guestlist every female ticket is paid', () {
      final n = _makeNotifier(guestlist: 0);
      n.incrementFemaleTickets();
      n.incrementFemaleTickets();
      expect(n.state.totalPrice, 1000);
    });

    test('registered guestlist spots reduce what is available', () {
      final n = _makeNotifier(guestlist: 3, registered: 3);
      n.incrementFemaleTickets();
      expect(n.state.totalPrice, 500);
    });

    test('decrement restores the guestlist spot and the price', () {
      final n = _makeNotifier(guestlist: 1);
      n.incrementFemaleTickets(); // free
      n.incrementFemaleTickets(); // paid 500
      expect(n.state.totalPrice, 500);
      n.decrementFemaleTickets(); // remove the paid one
      expect(n.state.femaleTicketCount, 1);
      expect(n.state.totalPrice, 0);
      expect(n.state.availableGuestlist, 0);
      n.decrementFemaleTickets(); // remove the free one
      expect(n.state.femaleTicketCount, 0);
      expect(n.state.availableGuestlist, 1);
      expect(n.state.totalPrice, 0);
    });

    test('decrement at zero is a no-op', () {
      final n = _makeNotifier();
      n.decrementFemaleTickets();
      expect(n.state.femaleTicketCount, 0);
    });
  });

  group('attendee names', () {
    test('all fields must be filled and non-blank', () {
      final n = _makeNotifier();
      n.incrementMaleTickets();
      n.incrementFemaleTickets();
      expect(n.areAllFieldsFilled(), isFalse);
      n.updateMaleAttendeeName(0, 'Ken');
      expect(n.areAllFieldsFilled(), isFalse);
      n.updateFemaleAttendeeName(0, '   ');
      expect(n.areAllFieldsFilled(), isFalse);
      n.updateFemaleAttendeeName(0, 'Yui');
      expect(n.areAllFieldsFilled(), isTrue);
    });

    test('names can be set out of order', () {
      final n = _makeNotifier();
      n.updateMaleAttendeeName(2, 'C');
      expect(n.state.maleAttendee, ['', '', 'C']);
    });

    test('no tickets means nothing to fill', () {
      expect(_makeNotifier().areAllFieldsFilled(), isTrue);
    });
  });
}
