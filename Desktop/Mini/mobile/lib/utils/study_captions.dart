import 'dart:math';

class StudyCaptions {
  static const List<String> _captions = [
    'Small daily progress beats last-minute panic every time.',
    'Future you is quietly thanking present you for starting early.',
    'Read the problem twice—most bugs hide in the first sentence.',
    'A 25-minute focused sprint beats 3 hours of staring at a PDF.',
    'Done is better than perfect when the portal closes at midnight.',
    'Debug your notes like you debug your code: one section at a time.',
    'Hydrate, stretch, and close at least one browser tab you forgot about.',
    'Why do programmers prefer dark mode? Because light attracts bugs.',
    'Rest is part of the syllabus—burnout doesn’t earn bonus marks.',
    'One page today is still a page you won’t have to cram tomorrow.',
    'Ship the draft first, polish the edges second.',
    'Your brain remembers what you test yourself on, not what you just highlight.',
  ];

  /// Returns one random caption to display for the current app launch.
  static String pickRandom() {
    final random = Random();
    return _captions[random.nextInt(_captions.length)];
  }
}