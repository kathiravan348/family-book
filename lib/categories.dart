/// The categories every family book starts with. A family can add its own,
/// and rename or remove any of these.
library;

/// By id: the name, and the sub-categories. The ids are written in the
/// family's sheets, so an id here is never changed or used again.
const spendingCategories = <String, (String, Map<String, String>)>{
  'groceries': (
    'Groceries',
    {
      'vegetables': 'Vegetables',
      'fruit': 'Fruit',
      'milk': 'Milk and curd',
      'grains': 'Rice, atta and dal',
      'oil': 'Oil and masala',
      'meat': 'Meat, fish and eggs',
      'snacks': 'Snacks and drinks',
      'cleaning': 'Soap and cleaning',
    },
  ),
  'eating': (
    'Eating out',
    {
      'restaurant': 'Restaurant',
      'delivery': 'Food delivery',
      'tea': 'Tea and snacks',
      'work': 'Lunch at work',
    },
  ),
  'travel': (
    'Fuel and travel',
    {
      'fuel': 'Petrol or diesel',
      'bus': 'Bus and train',
      'taxi': 'Auto and taxi',
      'service': 'Vehicle service',
      'parking': 'Parking and toll',
    },
  ),
  'school': (
    'School',
    {
      'fees': 'Fees',
      'tuition': 'Tuition',
      'books': 'Books and stationery',
      'uniform': 'Uniform',
      'bus': 'School bus',
      'activities': 'Exams and activities',
    },
  ),
  'health': (
    'Health',
    {
      'doctor': 'Doctor',
      'medicine': 'Medicine',
      'tests': 'Tests and scans',
      'hospital': 'Hospital',
      'teeth': 'Teeth and eyes',
      'fitness': 'Gym and fitness',
    },
  ),
  'clothes': (
    'Clothes and gifts',
    {
      'clothes': 'Clothes',
      'shoes': 'Shoes and bags',
      'gifts': 'Gifts',
      'jewellery': 'Jewellery',
      'tailor': 'Tailor and ironing',
    },
  ),
  'bills': (
    'Bills',
    {
      'power': 'Electricity',
      'water': 'Water',
      'gas': 'Cooking gas',
      'mobile': 'Mobile recharge',
      'internet': 'Internet and TV',
      'apps': 'Apps and subscriptions',
    },
  ),
  'rent': (
    'Rent and loan interest',
    {
      'rent': 'House rent',
      'interest': 'Loan interest',
      'upkeep': 'Building maintenance',
      'tax': 'Property tax',
    },
  ),
  'home': (
    'Home and repairs',
    {
      'repairs': 'Repairs',
      'furniture': 'Furniture',
      'machines': 'Fridge, fan and machines',
      'kitchen': 'Kitchen things',
      'garden': 'Garden',
    },
  ),
  'fun': (
    'Fun and trips',
    {
      'movies': 'Movies and shows',
      'trips': 'Trips and hotels',
      'games': 'Games and hobbies',
      'parties': 'Parties',
    },
  ),
  'other': ('Something else', {}),
  'helpers': (
    'Help at home',
    {'maid': 'Maid', 'cook': 'Cook', 'driver': 'Driver', 'watchman': 'Watchman'},
  ),
  'children': (
    'Children',
    {'baby': 'Baby things', 'toys': 'Toys', 'daycare': 'Day care', 'pocket': 'Pocket money'},
  ),
  'elders': (
    'Parents and elders',
    {
      'monthly': 'Monthly support',
      'extra': 'Extra money',
      'care': 'Care at home',
      'visits': 'Visits',
    },
  ),
  'personal': (
    'Personal care',
    {'hair': 'Haircut and salon', 'beauty': 'Cream and beauty', 'laundry': 'Laundry'},
  ),
  'festivals': (
    'Festivals and giving',
    {
      'pooja': 'Pooja things',
      'festival': 'Festival shopping',
      'functions': 'Weddings and functions',
      'donations': 'Donations',
    },
  ),
  'people': (
    'Money given',
    {'relatives': 'Relatives', 'friends': 'Friends', 'notback': 'Lent, not paid back'},
  ),
  'insurance': (
    'Insurance',
    {'life': 'Life', 'health': 'Health insurance', 'vehicle': 'Vehicle insurance'},
  ),
  'gadgets': (
    'Phones and gadgets',
    {
      'phone': 'Phone',
      'computer': 'Computer',
      'parts': 'Chargers and covers',
      'repair': 'Phone repair',
    },
  ),
  'taxes': (
    'Taxes and charges',
    {
      'income': 'Income tax',
      'bank': 'Bank charges',
      'government': 'Government fees',
      'fines': 'Fines',
    },
  ),
  'pets': ('Pets', {'food': 'Pet food', 'vet': 'Animal doctor'}),
};

const incomeCategories = {
  'salary': 'Salary',
  'pension': 'Pension',
  'bonus': 'Bonus',
  'interest': 'Interest',
  'rentin': 'Rent received',
  'otherin': 'Other income',
  'businessin': 'Business or shop',
  'sidework': 'Side work',
  'farmin': 'Farm income',
  'dividend': 'Dividends and profit',
  'giftin': 'Gift received',
  'refund': 'Refund or cashback',
  'sold': 'Things we sold',
  'benefit': 'Scholarship or benefit',
};
