import 'package:flutter/foundation.dart';

@immutable
class KitchenTip {
  const KitchenTip({
    required this.title,
    required this.doText,
    required this.dontText,
    required this.explanation,
    required this.emoji,
  });

  final String title;
  final String doText;
  final String dontText;
  final String explanation;
  final String emoji;

  static const List<KitchenTip> bundled = [
    KitchenTip(
      title: 'Give potatoes room',
      doText: 'Keep potatoes and onions in separate, airy spots.',
      dontText: 'Store them together in a closed bag.',
      explanation:
          'Potatoes and onions release gases and moisture that can affect one another during storage. Give each a cool, dry, ventilated place.',
      emoji: '🥔',
    ),
    KitchenTip(
      title: 'Save ripe bananas',
      doText: 'Peel and freeze bananas for smoothies or baking.',
      dontText: 'Leave extra ripe bananas on the counter.',
      explanation:
          'Freezing peeled bananas makes them easy to portion later. Use them in smoothies, pancakes, or banana bread.',
      emoji: '🍌',
    ),
    KitchenTip(
      title: 'Keep herbs handy',
      doText: 'Chop extra herbs and freeze them in small portions.',
      dontText: 'Let a whole bunch wilt unused.',
      explanation:
          'Small frozen herb portions are convenient for soups, sauces, and sautés. Add them straight from the freezer while cooking.',
      emoji: '🌿',
    ),
    KitchenTip(
      title: 'Make a stock bag',
      doText: 'Freeze clean vegetable trimmings for homemade stock.',
      dontText: 'Mix in spoiled or moldy scraps.',
      explanation:
          'Carrot ends, celery leaves, and onion skins can add flavor to a pot of stock. Keep a labeled freezer bag and add suitable trimmings as you cook.',
      emoji: '🥕',
    ),
    KitchenTip(
      title: 'Portion tomato paste',
      doText: 'Freeze leftover paste in small portions.',
      dontText: 'Keep an opened can forgotten in the fridge.',
      explanation:
          'Small portions are easy to add to sauces and stews. Transfer the frozen portions to a labeled container for convenient cooking.',
      emoji: '🍅',
    ),
    KitchenTip(
      title: 'Freeze bread slices',
      doText: 'Freeze spare slices and toast them as needed.',
      dontText: 'Leave a large loaf out until it dries.',
      explanation:
          'Separating bread into portions makes it simple to use only what you need. Toast slices directly from the freezer.',
      emoji: '🍞',
    ),
    KitchenTip(
      title: 'Use an eat-first spot',
      doText: 'Place items with earlier expiry dates near the front.',
      dontText: 'Hide them behind newer groceries.',
      explanation:
          'A visible eat-first area helps you notice ingredients that need attention sooner. Check the dates and condition before deciding how to use them.',
      emoji: '🧺',
    ),
    KitchenTip(
      title: 'Store berries dry',
      doText: 'Wash berries just before serving.',
      dontText: 'Put damp berries straight back in their box.',
      explanation:
          'Extra moisture can shorten the time berries keep their texture. Remove any damaged berries and keep the rest dry until you are ready to eat them.',
      emoji: '🍓',
    ),
    KitchenTip(
      title: 'Revive limp greens',
      doText: 'Soak suitable leafy greens briefly in cold water.',
      dontText: 'Leave wilted greens sitting in the sink.',
      explanation:
          'A short cold-water soak can help some leafy greens regain their crisp texture. Drain them well and use them soon in a meal.',
      emoji: '🥬',
    ),
    KitchenTip(
      title: 'Label freezer portions',
      doText: 'Add the food name and date to each freezer container.',
      dontText: 'Rely on memory to identify frozen portions.',
      explanation:
          'A clear label helps you find the right portion without opening every container. Include the date so you can plan what to use first.',
      emoji: '🏷️',
    ),
    KitchenTip(
      title: 'Plan with leftover rice',
      doText: 'Chill cooked rice promptly and plan a dish for it.',
      dontText: 'Leave cooked rice sitting out for hours.',
      explanation:
          'Portion and refrigerate cooked rice promptly, following local food-storage guidance. Use it in a planned meal such as fried rice.',
      emoji: '🍚',
    ),
    KitchenTip(
      title: 'Freeze citrus juice',
      doText: 'Freeze extra juice in measured portions.',
      dontText: 'Let cut citrus dry out unused.',
      explanation:
          'Measured juice portions are easy to add to dressings, marinades, and drinks. Label the container with the type of juice and date.',
      emoji: '🍋',
    ),
  ];
}
