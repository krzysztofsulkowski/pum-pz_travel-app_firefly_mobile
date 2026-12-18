Map<String, dynamic> boundaryFeature(String code, String id) => {
  'type': 'Feature',
  'id': id,
  'properties': {'code': code},
  'geometry': {
    'type': 'Polygon',
    'coordinates': [
      [
        [0, 0],
        [1, 0],
        [1, 1],
        [0, 0],
      ],
    ],
  },
};

Map<String, dynamic> boundaryFixture() => {
  'type': 'FeatureCollection',
  'version': 'Natural Earth 5.1.2',
  'features': [
    boundaryFeature('PL', 'pl'),
    boundaryFeature('CY', 'cy1'),
    boundaryFeature('CY', 'cy2'),
    boundaryFeature('DE', 'de'),
  ],
};
