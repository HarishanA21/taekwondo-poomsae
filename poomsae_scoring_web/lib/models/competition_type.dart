enum CompetitionType {
  singleOnePoomsae('Single - One Poomsae', 'One competitor performs one Poomsae'),
  singleTwoPoomsae('Single - Two Poomsae', 'One competitor performs two Poomsae'),
  teamOnePoomsae('Team - One Poomsae', 'Team performs one Poomsae together'),
  teamTwoPoomsae('Team - Two Poomsae', 'Team performs two Poomsae together'),
  pairPoomsae('Pair Poomsae', 'Two competitors perform Poomsae together');

  final String title;
  final String description;

  const CompetitionType(this.title, this.description);
}

