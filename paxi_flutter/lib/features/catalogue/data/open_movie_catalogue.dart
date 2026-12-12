import '../domain/open_movie.dart';

/// Hand-picked Blender Foundation open movies.
///
/// Each entry points to the film's official project/watch page and its own
/// licence page. Keep the listed attribution and original end credits intact.
/// Do not replace these source links with third-party mirrors without
/// rechecking the exact file, soundtrack, and licence for that upload.
const openMovieCatalogue = <OpenMovie>[
  OpenMovie(
    title: 'Big Buck Bunny',
    year: 2008,
    runtimeMinutes: 10,
    description:
        'A gentle giant bunny takes on three mischievous forest bullies.',
    licenseName: 'CC BY 3.0',
    attribution:
        '(c) copyright 2008, Blender Foundation / www.bigbuckbunny.org',
    projectUrl: 'https://peach.blender.org/',
    licenseUrl: 'https://peach.blender.org/about/',
  ),
  OpenMovie(
    title: 'Sintel',
    year: 2010,
    runtimeMinutes: 15,
    description:
        'A young woman crosses a harsh world to find the dragon she befriended.',
    licenseName: 'CC BY 3.0',
    attribution: '(c) copyright Blender Foundation | durian.blender.org',
    projectUrl: 'https://durian.blender.org/',
    licenseUrl: 'https://durian.blender.org/sharing/',
  ),
  OpenMovie(
    title: 'Tears of Steel',
    year: 2012,
    runtimeMinutes: 12,
    description:
        'A live-action sci-fi short about a team trying to change a robot-ravaged future.',
    licenseName: 'CC BY 3.0',
    attribution: '(CC) Blender Foundation | mango.blender.org',
    projectUrl: 'https://mango.blender.org/',
    licenseUrl: 'https://mango.blender.org/about/',
  ),
  OpenMovie(
    title: 'Elephants Dream',
    year: 2006,
    runtimeMinutes: 11,
    description:
        'Two explorers navigate a strange and seemingly endless machine world.',
    licenseName: 'CC BY 2.5',
    attribution:
        '(c) copyright 2006, Blender Foundation / Netherlands Media Art Institute / www.elephantsdream.org',
    projectUrl: 'https://orange.blender.org/',
    licenseUrl: 'https://orange.blender.org/blog/creative-commons-license-2/',
  ),
  OpenMovie(
    title: 'Spring',
    year: 2019,
    runtimeMinutes: 8,
    description:
        'A shepherd girl and her dog encounter ancient spirits in the mountains.',
    licenseName: 'CC BY 4.0',
    attribution: '© Blender Foundation | cloud.blender.org/spring',
    projectUrl: 'https://studio.blender.org/projects/spring/',
    licenseUrl: 'https://studio.blender.org/projects/spring/pages/about/',
  ),
];
