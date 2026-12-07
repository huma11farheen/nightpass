import 'package:clubship/event_ticket/buy_ticket_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fixtures.dart';

void main() {
  group('BuyTicketState.totalPriceWithTax', () {
    test('is zero when nothing is owed', () {
      expect(const BuyTicketState().totalPriceWithTax, 0);
    });

    test('adds 10% when service tax is not included', () {
      final state = BuyTicketState(
        totalPrice: 1000,
        event: fakeEvent(isServiceTaxIncluded: false),
      );
      expect(state.totalPriceWithTax, closeTo(1100, 0.001));
    });

    test('adds nothing when service tax is already included', () {
      final state = BuyTicketState(
        totalPrice: 1000,
        event: fakeEvent(isServiceTaxIncluded: true),
      );
      expect(state.totalPriceWithTax, 1000);
    });
  });

  group('BuyTicketState.guestlistAvailable', () {
    test('true only while spots remain', () {
      expect(const BuyTicketState(availableGuestlist: 1).guestlistAvailable,
          isTrue);
      expect(const BuyTicketState(availableGuestlist: 0).guestlistAvailable,
          isFalse);
    });
  });
}
