Feature: Shopping Cart - Display of Reservation Lines

  Background:
    Given there is an initial admin
    And there is a user
    And there is an inventory pool "Pool A"
    And the user is customer of pool "Pool A"
    And there is an inventory pool "Pool B"
    And the user is customer of pool "Pool B"
    And there is a model "DSLR Camera"
    And there is a model "Tripod"
    And the following items exist:
      | code | model       | pool   |
      | A1   | DSLR Camera | Pool A |
      | A2   | DSLR Camera | Pool A |
      | A3   | DSLR Camera | Pool A |
      | B1   | DSLR Camera | Pool B |
      | B2   | Tripod      | Pool B |


  Scenario: Grouping Reservations by Model, Dates and Pool

    Reservations are grouped into reservation lines.
    They are combined when model, start-date, end-date and inventory-pool are the same,
    otherwise multiple lines are shown (or editing a line would not be possible).

    Given the following reservations exist for the user:
      | quantity | model       | pool   | relative-start-date | relative-end-date   |
      | 1        | DSLR Camera | Pool A | ${Date.today}       | ${Date.tomorrow}    |
      | 1        | DSLR Camera | Pool A | ${Date.today}       | ${Date.tomorrow}    |
      | 1        | DSLR Camera | Pool A | ${30.days.from_now} | ${31.days.from_now} |
      | 1        | DSLR Camera | Pool B | ${Date.today}       | ${Date.tomorrow}    |
      | 1        | Tripod      | Pool B | ${Date.today}       | ${Date.tomorrow}    |
    When I log in as the user
    And I navigate to the cart
    And I sleep "0.5"
    Then I see the following lines in the "Items" section:
      | title          | body                                                                            |
      | 2× DSLR Camera | Pool A\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days)          |
      | 1× DSLR Camera | Pool B\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days)          |
      | 1× Tripod      | Pool B\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days)          |
      | 1× DSLR Camera | Pool A\n${format_date_range_short(30.days.from_now, 31.days.from_now)} (2 days) |


  Scenario: Sort order of the Reservation Lines

    Lines are sorted by start-date, then name of Pool, then name of Model.

    Given there is a model "Xylophone"
    And the following items exist:
      | code | model       | pool   |
      | B3   | Xylophone   | Pool B |
      | B4   | DSLR Camera | Pool B |
    And the following reservations exist for the user:
      | quantity | model       | pool   | relative-start-date | relative-end-date   |
      | 1        | DSLR Camera | Pool A | ${Date.today}       | ${Date.tomorrow}    |
      | 1        | DSLR Camera | Pool A | ${60.days.from_now} | ${61.days.from_now} |
      | 1        | DSLR Camera | Pool B | ${Date.today}       | ${Date.tomorrow}    |
      | 1        | DSLR Camera | Pool B | ${30.days.from_now} | ${31.days.from_now} |
      | 1        | Xylophone   | Pool B | ${30.days.from_now} | ${31.days.from_now} |
      | 1        | Tripod      | Pool B | ${Date.today}       | ${Date.tomorrow}    |
    When I log in as the user
    And I navigate to the cart
    And I sleep "0.5"
    Then I see the following lines in the "Items" section:
      | title          | body                                                                            |
      | 1× DSLR Camera | Pool A\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days)          |
      | 1× DSLR Camera | Pool B\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days)          |
      | 1× Tripod      | Pool B\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days)          |
      | 1× DSLR Camera | Pool B\n${format_date_range_short(30.days.from_now, 31.days.from_now)} (2 days) |
      | 1× Xylophone   | Pool B\n${format_date_range_short(30.days.from_now, 31.days.from_now)} (2 days) |
      | 1× DSLR Camera | Pool A\n${format_date_range_short(60.days.from_now, 61.days.from_now)} (2 days) |

  Scenario: Locale-/Language-based Formatting

    Text is shown in the chosen language,
    and dates are formatted according to the chosen locale.

    # Note: This scenario unlike others works with absolute dates because we want to test against
    # explicit date strings.

    Given the following reservations exist for the user:
      | quantity | model       | pool   | start-date | end-date   |
      | 1        | DSLR Camera | Pool A | 2101-02-13 | 2101-02-13 |
      | 1        | Tripod      | Pool B | 2101-02-13 | 2101-02-14 |
    And I log in as the user

    When I click on the user profile button
    And I select "English (UK)" from "Language"
    And I navigate to the cart
    And I sleep "0.5"
    Then I see the following lines in the "Items" section:
      | title          | body                                |
      | 1× DSLR Camera | Pool A\n13/02/2101 (1 day)          |
      | 1× Tripod      | Pool B\n13/02 – 14/02/2101 (2 days) |

    When I click on the user profile button
    And I select "Züritüütsch" from "Language"
    And I navigate to the cart
    And I sleep "0.5"
    Then I see the following lines in the "Gegenstände" section:
      | title          | body                                 |
      | 1× DSLR Camera | Pool A\n13.02.2101 (1 Tag)           |
      | 1× Tripod      | Pool B\n13.02. – 14.02.2101 (2 Tage) |


  Scenario: Reservations differing only in pickup location

    Reservation lines are grouped by model, dates, pool and pickup location. Reservations
    that differ only in where they are picked up end up in separate lines, each of which
    can be edited on its own.

    Given the inventory pool "Pool A" has the following details:
      | alternative pickup locations   | enabled |
      | transfer buffer before pick up | 0       |
    And the inventory pool "Pool A" has a pickup location "Media Lab"
    And the inventory pool "Pool A" has a pickup location "Studio Basement"
    And the following reservations exist for the user:
      | quantity | model       | pool   | pickup-location | relative-start-date | relative-end-date |
      | 1        | DSLR Camera | Pool A | Studio Basement | ${Date.today}       | ${Date.tomorrow}  |
      | 1        | DSLR Camera | Pool A |                 | ${Date.today}       | ${Date.tomorrow}  |
      | 1        | DSLR Camera | Pool A | Media Lab       | ${Date.today}       | ${Date.tomorrow}  |
    When I log in as the user
    And I navigate to the cart
    And I sleep "0.5"
    Then I see the following lines in the "Items" section:
      | title          | body                                                                            |
      | 1× DSLR Camera | Pool A\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days)          |
      | 1× DSLR Camera | Media Lab\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days)       |
      | 1× DSLR Camera | Studio Basement\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days) |

    When I click on the card with body containing "Studio Basement"
    And I see the "DSLR Camera" dialog
    And I see a form inside the dialog
    And I see the "Pickup location" section
    Then the "Pickup location" select shows "Studio Basement"

    When I click on "Confirm"
    Then the "DSLR Camera" dialog has closed
    And I sleep "0.5"
    Then I see the following lines in the "Items" section:
      | title          | body                                                                            |
      | 1× DSLR Camera | Pool A\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days)          |
      | 1× DSLR Camera | Media Lab\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days)       |
      | 1× DSLR Camera | Studio Basement\n${format_date_range_short(Date.today, Date.tomorrow)} (2 days) |
