import 'dart:convert';

import 'package:clubship/event_ticket/buy_ticket_view_model.dart';
import 'package:clubship/repository/ticket_repository.dart';
import 'package:clubship/repository/users_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/fixtures.dart';

/// A Supabase client whose network traffic goes to [handler] instead of the
/// internet, so no real purchase, charge or database write can happen.
SupabaseClient _clientWith(Future<http.Response> Function(http.Request) handler) =>
    SupabaseClient(
      'https://example.supabase.co',
      'anon-key',
      httpClient: MockClient(handler),
    );

void main() {
  group('TicketRepository.buyTicket', () {
    test('posts the order to the buy-ticket edge function', () async {
      http.Request? captured;
      final repo = TicketRepository(_clientWith((req) async {
        captured = req;
        return http.Response('{}', 200,
            headers: {'content-type': 'application/json'});
      }));

      final result = await repo.buyTicket(
        eventId: 'event-1',
        femaleCount: 1,
        maleCount: 2,
        payLater: false,
        femaleList: ['Yui'],
        maleList: ['Ken', 'Taro'],
        freeFemaleDrinkTickets: 1,
        freeMaleDrinkTickets: 2,
      );

      expect(result, ApiResult.success);
      expect(captured, isNotNull);
      expect(captured!.method.toUpperCase(), 'POST');
      expect(captured!.url.path, '/functions/v1/buy-ticket');
      expect(jsonDecode(captured!.body), {
        'eventId': 'event-1',
        'femaleTicketCount': 1,
        'maleTicketCount': 2,
        'payLater': false,
        'femaleAttendee': ['Yui'],
        'maleAttendee': ['Ken', 'Taro'],
        'skipGuestlist': false,
        'freeFemaleDrinkTickets': 1,
        'freeMaleDrinkTickets': 2,
      });
    });

    test('pay-at-the-door orders send payLater: true', () async {
      http.Request? captured;
      final repo = TicketRepository(_clientWith((req) async {
        captured = req;
        return http.Response('{}', 200,
            headers: {'content-type': 'application/json'});
      }));

      await repo.buyTicket(
        eventId: 'event-1',
        femaleCount: 0,
        maleCount: 1,
        payLater: true,
        femaleList: [],
        maleList: ['Ken'],
      );

      expect(jsonDecode(captured!.body)['payLater'], isTrue);
    });

    test('a server error is reported as failure, not thrown', () async {
      final repo = TicketRepository(_clientWith((req) async => http.Response(
          jsonEncode({'error': 'sold out'}), 500,
          headers: {'content-type': 'application/json'})));

      final result = await repo.buyTicket(
        eventId: 'event-1',
        femaleCount: 0,
        maleCount: 1,
        payLater: false,
        femaleList: [],
        maleList: ['Ken'],
      );

      expect(result, ApiResult.failure);
    });

    test('a network error is reported as failure', () async {
      final repo = TicketRepository(
          _clientWith((req) async => throw http.ClientException('offline')));

      final result = await repo.buyTicket(
        eventId: 'event-1',
        femaleCount: 1,
        maleCount: 0,
        payLater: false,
        femaleList: ['Yui'],
        maleList: [],
      );

      expect(result, ApiResult.failure);
    });
  });

  group('TicketRepository.addToGuestlist', () {
    test('posts to add-to-guestlist and succeeds', () async {
      http.Request? captured;
      final repo = TicketRepository(_clientWith((req) async {
        captured = req;
        return http.Response('{}', 200,
            headers: {'content-type': 'application/json'});
      }));

      final result = await repo.addToGuestlist(
        eventId: 'event-1',
        femaleCount: 2,
        maleCount: 0,
        isGuestlist: true,
        femaleList: ['Yui', 'Mio'],
        maleList: [],
      );

      expect(result, ApiResult.success);
      expect(captured!.url.path, '/functions/v1/add-to-guestlist');
      expect(jsonDecode(captured!.body)['femaleAttendee'], ['Yui', 'Mio']);
    });

    test('failure is reported when the function errors', () async {
      final repo = TicketRepository(_clientWith(
          (req) async => http.Response('{}', 500)));

      final result = await repo.addToGuestlist(
        eventId: 'event-1',
        femaleCount: 1,
        maleCount: 0,
        isGuestlist: true,
        femaleList: ['Yui'],
        maleList: [],
      );

      expect(result, ApiResult.failure);
    });
  });

  group('buying tickets end to end (select tickets, then purchase)', () {
    test('what the user selects is exactly what gets sent', () async {
      http.Request? captured;
      final client = _clientWith((req) async {
        captured = req;
        return http.Response('{}', 200,
            headers: {'content-type': 'application/json'});
      });
      final notifier = ButTicketViewModel(
        userRepository: UserRepository(client),
        ticketRepository: TicketRepository(client),
      );
      notifier.setEvent(fakeEvent(guestlist: 1));
      notifier.setPrice(menPrice: 1000, womenPrice: 500);

      notifier.incrementFemaleTickets(); // free (guestlist)
      notifier.incrementFemaleTickets(); // paid 500
      notifier.incrementMaleTickets(); // paid 1000
      notifier.updateFemaleAttendeeName(0, 'Yui');
      notifier.updateFemaleAttendeeName(1, 'Mio');
      notifier.updateMaleAttendeeName(0, 'Ken');

      expect(notifier.areAllFieldsFilled(), isTrue);
      expect(notifier.state.totalPrice, 1500);
      expect(notifier.state.totalPriceWithTax, closeTo(1650, 0.001));

      final s = notifier.state;
      final result = await notifier.ticketRepository.buyTicket(
        eventId: s.eventId!,
        femaleCount: s.femaleTicketCount,
        maleCount: s.maleTicketCount,
        payLater: false,
        femaleList: s.femaleAttendee,
        maleList: s.maleAttendee,
      );

      expect(result, ApiResult.success);
      final body = jsonDecode(captured!.body);
      expect(body['eventId'], 'event-1');
      expect(body['femaleTicketCount'], 2);
      expect(body['maleTicketCount'], 1);
      expect(body['femaleAttendee'], ['Yui', 'Mio']);
      expect(body['maleAttendee'], ['Ken']);
    });
  });
}
