import 'package:clubship/data/supabase_models/club.dart';
import 'package:clubship/event/event_view_model.dart';

Club fakeClub() => Club(
      id: 'club-1',
      createdAt: '2026-01-01T00:00:00Z',
      openingTime: '22:00',
      closingTime: '05:00',
      description: 'Test club',
      femalePrice: 500,
      menPrice: 1000,
      name: 'Test Club',
      lat: 35.0,
      lng: 139.0,
      femaleDrinkTicket: 1,
      maleDrinkTicket: 1,
      guestlist: 3,
      guestlistDiscount: 0,
    );

EventViewModel fakeEvent({
  int guestlist = 3,
  int registeredGuestlist = 0,
  bool isServiceTaxIncluded = false,
  bool payAtTheDoor = false,
}) =>
    EventViewModel(
      id: 'event-1',
      createdAt: '2026-01-01T00:00:00Z',
      name: 'Test Event',
      image: 'https://example.com/e.png',
      femalePrice: 500,
      malePrice: 1000,
      startDate: '2026-12-31',
      endDate: '2027-01-01',
      locationAddress: 'Tokyo',
      gustlist: guestlist,
      registeredGuestlist: registeredGuestlist,
      isServiceTaxIncluded: isServiceTaxIncluded,
      payAtTheDoor: payAtTheDoor,
      club: fakeClub(),
    );
