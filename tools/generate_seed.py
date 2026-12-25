#!/usr/bin/env python3
"""Seed data generator for "Victors League - The Business of Football".

Writes four files into this repository:

    database/05_seed_data.sql               reference data, people, contracts, budget, rules
    database/06_competition_fixtures.sql    draw, fixtures, results, tickets, match costs
    database/09_staging_and_practice.sql    deliberately faulty import rows, practice payments
    database/checks/control_totals.sql      the same totals, worked out here and re-queried there

It needs Python 3.10 or later and nothing else. From the repository folder:

    python tools/generate_seed.py

How to read this file
    1. Settings and helpers
    2. Reference data (clubs, countries, names, partners)
    3. Competition: draw, results, bracket
    4. Matches: tickets, attendance, officials
    5. People: players, staff and their contracts
    6. Club and organiser finance
    7. Staging and practice rows
    8. Tables and control totals
    9. SQL writer and main()

Rules this script follows
    * Same seed, same bytes. No clock, no locale, no iteration over sets.
    * Each area has its own random stream, so changing one leaves the others alone.
    * Money is decimal.Decimal, rounded half up as PostgreSQL round(numeric) does.
    * Python writes facts only. Standings, awards, payroll and broadcast shares are worked
      out here privately, to steer the data and to check it. PostgreSQL works them out again.
    * Any broken promise stops the run. Nothing is repaired silently.

Every club, stadium, person, company and amount is invented. Countries and cities are real.
"""

from __future__ import annotations

import argparse
import math
import random
import unicodedata
from collections import defaultdict
from datetime import date, timedelta
from decimal import ROUND_HALF_UP, Decimal, getcontext
from fractions import Fraction
from pathlib import Path

# =====================================================================
# 1. Settings and helpers
# =====================================================================

SEED = 20261228
SEED_VERSION = "1.0.0"
MAX_TRIES = 200_000
ROWS_PER_INSERT = 500

SEASON_ID = 1
ORGANISER = 1
SETTLEMENT = date(2026, 12, 28)
YEAR_START = date(2026, 1, 1)
FINAL_DATE = date(2026, 12, 19)
FINAL_STADIUM = 106
FINAL_FIXTURE = 5001
VENUE_HIRE = Decimal("1500000.00")
EMPLOYER_RATE = Decimal("0.15")
MANAGER_WIN_BONUS = Decimal("5000.00")
MANAGER_CHANGE_CLUB = 304
MANAGER_CHANGE_ONE_OFF = Decimal("6000000.00")
BROADCAST_POOL = Decimal("40000000.00")

getcontext().prec = 50
PENNY = Decimal("0.01")
ZERO = Decimal("0.00")


class SeedError(RuntimeError):
    """The data does not keep a promise made in the design."""


def require(condition: bool, message: str) -> None:
    """Like assert, but still active when Python runs with -O."""
    if not condition:
        raise SeedError(message)


def money(value) -> Decimal:
    """Round to whole pence, half up. PostgreSQL round(numeric, 2) does the same for
    positive amounts, which is what lets Python and SQL agree to the penny."""
    if isinstance(value, float):
        value = Decimal(repr(value))
    return Decimal(value).quantize(PENNY, rounding=ROUND_HALF_UP)


def millions(value) -> Decimal:
    return money(Decimal(str(value)) * 1_000_000)


def round_to(value, step: int) -> Decimal:
    """Round to the nearest `step` pounds."""
    units = (Decimal(repr(value)) if isinstance(value, float) else Decimal(value)) / step
    return money(units.quantize(Decimal(1), rounding=ROUND_HALF_UP) * step)


def total(amounts) -> Decimal:
    return sum(amounts, ZERO)


class Stream:
    """A named random stream. Only Random.random() is used, because the other methods of
    the random module may change between Python versions."""

    def __init__(self, area: str):
        self._next = random.Random(f"{SEED}:{area}").random

    def between(self, low: float, high: float) -> float:
        return low + (high - low) * self._next()

    def whole(self, low: int, high: int) -> int:
        """A whole number from low to high, both included."""
        return low + int(self._next() * (high - low + 1))

    def chance(self, probability: float) -> bool:
        return self._next() < probability

    def pick(self, items):
        return items[int(self._next() * len(items))]

    def shuffled(self, items) -> list:
        result = list(items)
        for i in range(len(result) - 1, 0, -1):
            j = int(self._next() * (i + 1))
            result[i], result[j] = result[j], result[i]
        return result

    def poisson(self, mean: float, cap: int) -> int:
        """Inverse transform: walk up the distribution until the draw is covered."""
        draw, k = self._next(), 0
        term = covered = math.exp(-mean)
        while draw > covered and k < cap:
            k += 1
            term *= mean / k
            covered += term
        return k


def month_index(day: date) -> int:
    """Whole months since year 0, so two dates can be compared in months."""
    return day.year * 12 + day.month - 1


def add_months(day: date, months: int) -> date:
    index = month_index(day) + months
    return date(index // 12, index % 12 + 1, day.day)


def month_end(year: int, month: int) -> date:
    return add_months(date(year, month, 1), 1) - timedelta(days=1)


def close_date(year: int, month: int) -> date:
    """Books close at month end, except December 2026, which closed early for settlement."""
    return SETTLEMENT if (year, month) == (2026, 12) else month_end(year, month)


def plain(text: str) -> str:
    """Lower case without accents, for e-mail addresses and the name block-list."""
    text = text.translate(str.maketrans({"ø": "o", "Ø": "O", "ı": "i", "ß": "ss", "ł": "l", "Ł": "L", "đ": "d",
                                         "Đ": "D", "ð": "d", "Þ": "Th", "æ": "ae", "Æ": "Ae", "ə": "a", "Ə": "A"}))
    text = unicodedata.normalize("NFKD", text)
    return "".join(ch for ch in text if not unicodedata.combining(ch)).lower()


def split_total(amount: Decimal, weights: list[float]) -> list[Decimal]:
    """Share an amount by weight, in pence, with the rounding difference in the largest share."""
    whole = sum(Decimal(repr(w)) for w in weights)
    parts = [money(amount * Decimal(repr(w)) / whole) for w in weights]
    parts[weights.index(max(weights))] += amount - sum(parts)
    return parts


# =====================================================================
# 2. Reference data
# =====================================================================

# One line per club. The last five columns are targets that steer the generator, not facts:
#   income   external income for 2026, GBP million
#   pay      employment cost as a share of income
#   over     overheads as a share of income
#   price    general admission in the group stage, GBP
#   fill     typical turnstile attendance as a share of usable seats
CLUB_COLUMNS = ("name", "country", "city", "founded", "stadium", "capacity", "opened",
                "income", "pay", "over", "price", "fill")
CLUBS = {row[0]: dict(zip(CLUB_COLUMNS, row[1:])) for row in [
    (101, "Roten FC", "GER", "Munich", 1902, "Föhrenwald Arena", 72000, 2004, 220, .62, .20, 47, .91),
    (102, "Merengues FC", "ESP", "Madrid", 1899, "Estadio Valdeluna", 78000, 1951, 205, .65, .19, 46, .86),
    (103, "Rouge-et-Bleu FC", "FRA", "Paris", 1921, "Stade des Grands Quais", 78000, 1974, 190, .66, .20, 50, .95),
    (104, "Reds FC", "ENG", "Liverpool", 1893, "Harbour Reach", 61000, 1908, 130, .85, .15, 44, .90),
    (105, "Nerazzurri FC", "ITA", "Milan", 1909, "Stadio Porta Lunare", 70000, 1932, 150, .66, .205, 42, .84),
    (106, "Citizens FC", "ENG", "Manchester", 1886, "Loomgate Stadium", 68000, 2006, 185, .64, .19, 45, .89),
    (107, "Gunners FC", "ENG", "London", 1888, "Foundry Lane", 60500, 1999, 165, .60, .185, 50, .92),
    (108, "Blaugrana FC", "ESP", "Barcelona", 1901, "Estadi Turó Blau", 64000, 1963, 140, .64, .20, 41, .80),
    (201, "Schwarzgelben FC", "GER", "Dortmund", 1911, "Kohlenring Stadion", 74000, 1978, 110, .66, .20, 34, .92),
    (202, "Giallorossi FC", "ITA", "Rome", 1924, "Stadio Sette Archi", 58000, 1955, 95, .75, .25, 36, .82),
    (203, "Leões FC", "POR", "Lisbon", 1907, "Estádio Cais Dourado", 48500, 2002, 82, .61, .21, 33, .79),
    (204, "Villans FC", "ENG", "Birmingham", 1879, "Tanner's Hill", 29500, 1897, 66, .73, .205, 29, .87),
    (205, "Dragões FC", "POR", "Porto", 1898, "Estádio Ponte Velha", 46000, 2001, 64, .63, .22, 32, .81),
    (206, "Red Devils FC", "ENG", "Manchester", 1884, "Brindle Moor", 71500, 1912, 125, .67, .20, 45, .88),
    (207, "Blauw-Zwart FC", "BEL", "Bruges", 1896, "Minnewerf Stadion", 29000, 1975, 58, .58, .21, 33, .83),
    (208, "Verdiblancos FC", "ESP", "Seville", 1910, "Estadio Naranjal Viejo", 52000, None, 78, .62, .20, 34, .85),
    (301, "Trots van Zuid FC", "NED", "Rotterdam", 1912, "Kadehaven Stadion", 47000, 1937, 50, .59, .21, 32, .90),
    (302, "Dogues FC", "FRA", "Lille", 1944, "Stade du Beffroi Blanc", 45500, 2012, 38, .64, .22, 30, .70),
    (303, "Gule Horde FC", "NOR", "Bodø", 1917, "Midnattsol Stadion", 21000, 1966, 64, .65, .21, 38, .88),
    (304, "Partenopei FC", "ITA", "Naples", 1926, "Stadio Golfo Antico", 54000, 1959, 39, .74, .19, 30, .72),
    (305, "Roten Bullen FC", "GER", "Leipzig", 2009, "Lindenbogen Arena", 44000, 2010, 52, .62, .20, 32, .78),
    (306, "Submarino FC", "ESP", "Villarreal", 1923, "Estadio Azulejo", 23500, 1925, 46, .58, .20, 35, .82),
    (307, "Kanaryalar FC", "TUR", "Istanbul", 1908, "Martı Körfezi Stadyumu", 50000, 1982, 71, .62, .20, 31, .89),
    (308, "Hirnyky FC", "UKR", "Donetsk", 1936, "Kopalnya Arena", 39000, None, 40, .58, .23, 28, .64),
    (401, "Sešívaní FC", "CZE", "Prague", 1895, "Stadion Zlatá Lávka", 20500, 2008, 36, .60, .21, 32, .86),
    (402, "Belasí FC", "SVK", "Bratislava", 1919, "Štadión Modrý Breh", 22000, 2019, 24, .61, .23, 29, .71),
    (403, "Schwaben FC", "GER", "Stuttgart", 1894, "Rebenhang Stadion", 57000, 1993, 70, .65, .21, 35, .88),
    (404, "Kitrinomavri FC", "GRE", "Athens", 1927, "Stadio Chryso Alsos", 31000, None, 34, .63, .22, 30, .80),
    (405, "Athletiker FC", "AUT", "Linz", 1908, "Stahlufer Arena", 19500, 2021, 28, .56, .22, 31, .77),
    (406, "Sang et Or FC", "FRA", "Lens", 2025, "Stade de la Fosse Neuve", 38000, 1984, 27, .66, .24, 28, .84),
    (407, "Mørkeblå FC", "NOR", "Stavanger", 1899, "Fjordgata Stadion", 18500, 2003, 26, .58, .21, 34, .99),
    (408, "Owls FC", "AZE", "Baku", 2015, "Khazri Arena", 26000, 2017, 15.5, .60, .21, 28, .66),
]}
CLUB_IDS = sorted(CLUBS)

# Clubs with a job to do in the lessons.
COMMERCIAL_LEADER, GATE_LEADER, HIGH_WAGES = 101, 103, 104
NEUTRAL_HOST, DEEP_RUN, WEAK_CASH = 106, 202, 204
LOW_SPONSOR, EARLY_EXIT, UNDISCLOSED = 305, 306, 307
NEW_ENTITY, SMALL_AND_FULL, NO_SPONSOR = 406, 407, 408
INCOME_TIE = (205, 303)
COST_TIE = (105, 107)

# code: (name, first names, surnames). Common names, mixed at random. Where surnames change
# with gender, the first names are chosen to match the form listed.
COUNTRIES = {
    "ENG": ("England", "Oliver Harry Jack Charlie Thomas George Alfie Freddie Joseph Samuel Lewis Callum Nathan Ryan Owen Emily Grace Hannah Lucy Rebecca",
            "Ashworth Bramley Clayton Dawlish Eastham Fairclough Garside Hartnoll Ingham Jessop Kershaw Langstaff Marsden Norcliffe Openshaw Pickles Redfern Stansfield Thornley Underhill Verity Wainwright Yardley Birtles Cartledge Duckworth Ellershaw Holroyd"),
    "GER": ("Germany", "Lukas Felix Jonas Maximilian Moritz Tobias Sebastian Florian Fabian Niklas Benedikt Matthias Anna Katharina Lena Julia Jan Simon",
            "Achenbach Baumgarten Dietrich Eberhardt Falkenberg Grünewald Hartmann Jäger Kirchner Lindemann Morgenroth Nettelbeck Oppermann Pfeiffer Rademacher Schönfeld Trautwein Uhlig Vollmer Wiesner Zeidler Brückner Hölscher Steinbach"),
    "ESP": ("Spain", "Alejandro Adrián Javier Rubén Iván Diego Hugo Marcos Álvaro Óscar Víctor Jaime Gonzalo Lucía Marta Elena Carmen Andrés",
            "Arriaga Bermejo Cebrián Dorado Escribano Figueroa Galindo Hinojosa Izquierdo Jurado Lozano Montero Navarrete Olmedo Pastor Quintana Rebollo Salgado Tejada Urrutia Vizcaíno Zaragoza Cañizal Peñalver"),
    "FRA": ("France", "Antoine Julien Mathieu Nicolas Clément Baptiste Romain Maxime Quentin Thibaut Guillaume Damien Camille Élodie Manon Céline Rémi Étienne",
            "Aubert Berthelot Chevallier Delacourt Estève Forestier Gauthier Hébert Jacquet Lacombe Marchand Noël Ollivier Perrin Quesnel Rousselot Sauvage Tessier Vasseur Weiss Bonnefoy Crépin Dufresne Lemoine"),
    "ITA": ("Italy", "Marco Luca Matteo Andrea Francesco Davide Simone Stefano Riccardo Nicola Giacomo Tommaso Giulia Chiara Federica Elisa Pietro Emanuele",
            "Amoretti Battaglia Caruso Damiani Fabbri Ferrante Galluzzo Lombardo Marchetti Negroni Orlandini Pellegrino Quaranta Ricciardi Santoro Tedeschi Valentini Zanetta Bellucci Colonna Farina Guidi Montanari Silvestri"),
    "POR": ("Portugal", "João Miguel Tiago Diogo André Rui Gonçalo Duarte Hugo Nuno Ricardo Vasco Inês Mariana Catarina Rita Pedro Tomás",
            "Abrantes Bettencourt Carvalhais Domingues Estrela Figueiredo Gouveia Henriques Leitão Mascarenhas Nogueira Pacheco Quaresma Rebelo Saraiva Teles Valadares Xavier Brandão Cordeiro Falcão Medeiros"),
    "BEL": ("Belgium", "Pieter Wout Jeroen Bram Dries Maarten Laurens Arthur Louis Sofie Lotte Marie Joris Senne",
            "Aerts Bogaert Claessens Declercq Engelen Goossens Hendrickx Janssens Lambrecht Maes Naessens Pauwels Schepers Thijs Verhaegen Willems"),
    "NED": ("Netherlands", "Daan Bas Joost Thijs Ruben Sander Jasper Niels Stijn Koen Sanne Femke Lieke Gijs",
            "Bakker Brouwer Dekker Groeneveld Hoekstra Jonker Kuipers Meijer Oosterhuis Postma Schouten Terpstra Veenstra Wiersma Zijlstra Hofman"),
    "NOR": ("Norway", "Magnus Sander Henrik Jonas Kristian Eirik Håkon Sindre Vegard Øyvind Ingrid Silje Kari Tobias",
            "Aasen Bakken Dahl Eide Fossum Grønli Haugland Iversen Kvamme Lunde Myhre Nygård Østby Røed Solbakk Tveit Vik Moen"),
    "TUR": ("Türkiye", "Mehmet Emre Burak Kerem Ozan Serkan Tolga Umut Volkan Cem Elif Zeynep Ayşe Barış",
            "Aksoy Bayraktar Çetin Doğan Erdem Gündüz Işık Karaca Korkmaz Özdemir Polat Şahin Taşkın Uysal Yalçın Yıldırım"),
    "UKR": ("Ukraine", "Andriy Bohdan Dmytro Ihor Maksym Mykola Oleh Pavlo Serhiy Taras Olena Iryna Yuriy Roman",
            "Bondarenko Chornenko Danylenko Havrylenko Ivashchenko Klymenko Lysenko Marchenko Nazarenko Oliynyk Petrenko Romanenko Savchuk Tkachenko Vasylenko Zakharchenko"),
    "CZE": ("Czechia", "Jakub Ondřej Vojtěch Lukáš Martin Filip Matěj Radek Petr Michal Štěpán Dominik Jiří Marek",
            "Bartoš Doležal Fiala Hájek Jelínek Kolář Kratochvíl Malý Novotný Pokorný Růžička Sedláček Šimek Urban Vaněk Zeman"),
    "SVK": ("Slovakia", "Marek Peter Juraj Tomáš Michal Ján Matúš Branislav Richard Pavol Dušan Igor Samuel Adam",
            "Balog Chovanec Ďurica Farkaš Gajdoš Hudák Kováč Lukáč Mihálik Oravec Polák Sloboda Tóth Vrábel Zelenák Molnár"),
    "GRE": ("Greece", "Giorgos Dimitris Nikos Kostas Yannis Panagiotis Vasilis Christos Alexandros Stavros Spyros Manolis Petros Thanos",
            "Alexiou Dimitriou Economou Galanis Ioannou Kalogeropoulos Lambrou Makris Nikolaidis Oikonomidis Papadakis Rallis Stathopoulos Tsakiris Vlachos Zervas"),
    "AUT": ("Austria", "Philipp Manuel Dominik Alexander Clemens Stefan Michael Lorenz Valentin Raphael Theresa Magdalena Paul Elias",
            "Auer Brandstätter Danninger Eder Fuchsberger Gruber Haslinger Kofler Leitner Mayrhofer Neubauer Pichler Reiter Schwaiger Wimmer Zauner"),
    "AZE": ("Azerbaijan", "Elvin Rəşad Orxan Tural Vüqar Kamran Nicat Samir Ruslan Anar Zaur Cavid Emin Fuad",
            "Abbasov Babayev Cəfərov Əliyev Hacıyev İsmayılov Kərimov Mirzəyev Nəbiyev Orucov Quliyev Rəhimov Səfərov Vəliyev"),
    "SUI": ("Switzerland", "Reto Urs Beat Nils Dario Yannick Loris Silvan Corinne Nadia", "Amstutz Brunner Fankhauser Gerber Hofer Imhof Keller Lüthi Meier Zbinden"),
    "SWE": ("Sweden", "Erik Oskar Axel Linus Viktor Gustav Albin Elin Sara Johan", "Andersson Berglund Dahlström Ekström Forslund Holmgren Lindqvist Nordin Sandberg Åkesson"),
    "DEN": ("Denmark", "Mads Rasmus Frederik Kasper Mikkel Søren Emil Astrid Freja Anders", "Bech Christoffersen Dalgaard Frandsen Holst Jespersen Kirkegaard Lauridsen Overgaard Skovgaard"),
    "POL": ("Poland", "Paweł Kamil Tomasz Bartosz Mateusz Krzysztof Wojciech Łukasz Piotr Marcin", "Adamczyk Borkowski Domański Górski Jaworski Kaczmarek Malinowski Pawlak Sikora Wójcik"),
    "CRO": ("Croatia", "Ante Ivan Josip Marko Stipe Tomislav Zvonimir Ana Petra Mate", "Babić Đurić Grgić Horvat Jukić Knežević Marić Novak Pavlović Vidović"),
    "SRB": ("Serbia", "Miloš Nemanja Stefan Vladimir Uroš Bojan Dragan Jelena Milica Nikola", "Antić Bogdanović Cvetković Đorđević Ilić Janković Lazić Nikolić Radovanović Stanković"),
    "ROU": ("Romania", "Andrei Bogdan Cristian Florin Ionuț Mihai Răzvan Ioana Alina Vlad", "Barbu Ciobanu Dumitru Enache Florea Iordache Munteanu Rusu Stoica Vasile"),
    "HUN": ("Hungary", "Ádám Bence Dávid Gergő László Máté Zoltán Eszter Réka Balázs", "Balogh Bíró Fekete Hegedűs Kiss Lakatos Németh Papp Szűcs Takács"),
    "FIN": ("Finland", "Aleksi Eero Juho Mikko Onni Tuomas Ville Aino Laura Otto", "Heikkinen Järvinen Koskinen Laine Mäkelä Nieminen Rantanen Salonen Virtanen Heinonen"),
    "SCO": ("Scotland", "Angus Cameron Euan Fraser Hamish Lachlan Rory Ailsa Eilidh Struan", "Abercrombie Buchanan Drummond Galbraith Kinnaird Lockhart MacAulay Ogilvie Sinclair Urquhart"),
    "IRL": ("Ireland", "Cian Conor Darragh Eoin Fionn Oisín Pádraig Aoife Niamh Cormac", "Brannigan Cassidy Devlin Fallon Geraghty Hanlon Mulcahy Nolan Quigley Tierney"),
    "ISL": ("Iceland", "Aron Birkir Einar Gunnar Kári Ólafur Sigurður Bjarki Ragnar Þór", "Arnarson Björnsson Einarsson Friðriksson Halldórsson Jónasson Magnússon Pálsson Stefánsson Þórarinsson"),
    "GEO": ("Georgia", "Davit Giorgi Irakli Lasha Levan Nika Zurab Nino Tamar Sandro", "Abashidze Beridze Chikovani Gelashvili Japaridze Kapanadze Lomidze Maisuradze Tsiklauri Gogoladze"),
    "BRA": ("Brazil", "Bruno Caio Eduardo Felipe Gustavo Henrique Leandro Mateus Rafael Thales Vinícius Wesley Igor Danilo", "Almeida Barros Camargo Duarte Freitas Guimarães Lacerda Moreira Nascimento Peixoto Ribeiro Sampaio Teixeira Vasconcelos"),
    "ARG": ("Argentina", "Agustín Facundo Ezequiel Gastón Joaquín Leandro Matías Nahuel Santiago Tomás Franco Ignacio", "Aguirre Benítez Cabrera Echagüe Giménez Ledesma Maldonado Ojeda Peralta Quiroga Sosa Villalba"),
    "URU": ("Uruguay", "Bruno Federico Gastón Mauricio Nicolás Rodrigo Sebastián Martín Emiliano Alfonso", "Arrieta Bentos Cardozo Etcheverry Larrosa Machado Olivera Pintos Techera Viera"),
    "COL": ("Colombia", "Andrés Camilo Carlos Edwin Jhon Julián Mauricio Santiago Yeison Daniel", "Arango Betancur Castaño Echeverri Giraldo Londoño Mosquera Osorio Restrepo Vallejo"),
    "MEX": ("Mexico", "Alan César Emilio Gerardo Héctor Jorge Luis Raúl Uriel Rodrigo", "Arellano Barrera Cisneros Delgadillo Espinoza Garza Mendoza Orozco Rentería Villanueva"),
    "USA": ("United States", "Austin Brandon Cole Dylan Ethan Hunter Jordan Logan Tyler Mason", "Bradshaw Caldwell Donnelly Ellison Granger Hollister Kendrick McAllister Preston Whitaker"),
    "SEN": ("Senegal", "Abdoulaye Cheikh Ibrahima Lamine Mamadou Moussa Ousmane Papa Pape Souleymane", "Badji Diatta Fall Gaye Mbengue Ndiaye Niang Sagna Sow Thiam"),
    "NGA": ("Nigeria", "Chidi Emeka Femi Ikenna Kelechi Obinna Samuel Tunde Uche Victor", "Adebayo Bankole Chukwu Eze Lawal Nwosu Obi Ogunleye Okafor Yusuf"),
    "GHA": ("Ghana", "Daniel Emmanuel Francis Isaac Joseph Kwabena Kwame Kofi Yaw Richmond", "Acheampong Agyeman Amoah Boakye Danso Frimpong Mensah Osei Owusu Sarpong"),
    "CIV": ("Côte d'Ivoire", "Aboubacar Adama Franck Hamed Jean Kouadio Serge Seydou Souleymane Yacouba", "Assamoi Bamba Coulibaly Diarrassouba Koffi Konaté Kouamé Ouattara Sangaré Yao"),
    "CMR": ("Cameroon", "Alain Christian Fabrice Georges Joël Martin Patrick Pierre Stéphane Yvan", "Atangana Ebongue Fotso Kamga Mbarga Ndongo Ngono Owona Tchoupo Zambo"),
    "MAR": ("Morocco", "Amine Ayoub Bilal Hamza Ilias Khalid Mehdi Nabil Soufiane Youssef", "Alaoui Benjelloun Chraibi El-Fassi Idrissi Kabbaj Lahlou Mansouri Naciri Tazi"),
    "ALG": ("Algeria", "Adel Farid Karim Nadir Rachid Reda Samir Sofiane Yacine Zakaria", "Belkacem Benali Boukhalfa Cherif Djebbar Hamidi Khelifi Mebarki Saadi Ziani"),
    "JPN": ("Japan", "Daiki Haruto Kaito Kenta Ren Riku Shota Takumi Yuki Yuto", "Fujimoto Hayashi Ishikawa Kimura Matsuda Nakajima Okada Sakamoto Shimizu Yamashita"),
    "KOR": ("South Korea", "Dong-hyun Hyun-woo Jae-sung Ji-hoon Jun-ho Min-jun Seung-min Sung-jin Tae-yang Woo-jin", "Bae Choi Han Jang Jeong Kang Lim Noh Shin Yoon"),
    "AUS": ("Australia", "Angus Blake Cooper Darcy Flynn Hayden Jarrod Lachlan Mitchell Toby", "Barraclough Chadwick Fitzgerald Gillespie Hargreave Kingsley Lawson Paterson Tillman Wentworth"),
}
COUNTRY_ID = {code: number for number, code in enumerate(COUNTRIES, start=1)}

# Well-known football people whose names the lists above could otherwise produce.
BLOCKED_NAMES = {plain(name) for name in """
George Eastham;Harry Eastham;Thomas Dietrich;Lukas Hartmann;Julia Jäger;Maximilian Pfeiffer;Marcos Montero;Rubén Vizcaíno;
Hugo Vizcaíno;Javier Lozano;Bryan Zaragoza;Javier Zaragoza;Nicolas Weiss;Romain Perrin;Gaëtan Perrin;Rémi Gauthier;Marco Ferrante;
Francesco Caruso;Matteo Pellegrino;Mauricio Pellegrino;Luca Caruso;Emanuele Valentini;Nicola Valentini;Luca Marchetti;Federico Marchetti;
Ricardo Quaresma;Rui Quaresma;Ricardo Nogueira;Pedro Henriques;Miguel Xavier;Daniel Figueiredo;André Teles;Rui Cordeiro;
Jeroen Thijs;Pieter Goossens;Lotte Goossens;Bas Dekker;Wout Aerts;Bas Kuipers;Björn Kuipers;Jerdy Schouten;Ruben Schouten;Jan Willems;
Magnus Dahl;Jonas Solbakken;Magnus Myhre;Tobias Myhre;Jonas Bakken;Emre Doğan;Volkan Şahin;Cem Karaca;Kerem Şahin;Burak Yıldırım;
Serhiy Nazarenko;Andriy Nazarenko;Ruslan Romanenko;Dmytro Bondarenko;Andriy Bondarenko;Serhiy Petrenko;Andriy Vasylenko;Yuriy Vasylenko;
Martin Doležal;Tomáš Malý;Petr Novotný;Jiří Jelínek;Jiří Novotný;Martin Fiala;Michal Sedláček;Petr Fiala;Martin Hájek;Jakub Jelínek;Filip Novotný;
Ján Ďurica;Peter Sloboda;Juraj Chovanec;Jozef Chovanec;Ján Kováč;Radoslav Kováč;Róbert Vrábel;Adam Zelenák;Peter Molnár;Pavol Farkaš;
Dimitris Nikolaidis;Demis Nikolaidis;Giorgos Economou;Nikos Dimitriou;Nikos Papadakis;Michael Gruber;Clemens Pichler;Stefan Leitner;
Kamran Abbasov;Samir Babayev;Ruslan Abbasov;Rəşad Kərimov;Samir Kərimov;Leyla Əliyeva;Ruslan Quliyev;Emin Quliyev;Kamran Quliyev;Emin Əliyev;
Fabian Frei;Yannick Keller;Johan Andersson;Sven Andersson;Viktor Lindqvist;Mikkel Christoffersen;Marcin Pawlak;Kamil Wójcik;Tomasz Borkowski;
Marko Babić;Ivan Horvat;Marko Pavlović;Ivan Pavlović;Tomislav Marić;Marko Marić;Ivan Jukić;Marko Jukić;Ante Vidović;
Uroš Đorđević;Nikola Stanković;Dejan Stanković;Stefan Ilić;Luka Ilić;Nemanja Nikolić;Stefan Nikolić;Nikola Ilić;Nikola Antić;Dragan Stanković;
Mihai Stoica;Florin Florea;Vlad Munteanu;Dorinel Munteanu;Andrei Florea;László Kiss;Balázs Balogh;Zoltán Kiss;Dávid Hegedűs;László Papp;Krisztián Németh;
Mikko Virtanen;Otto Virtanen;Kevin Nolan;Kieran Tierney;Scott Sinclair;Cameron Sinclair;Aron Einarsson;Gunnar Magnússon;Ólafur Stefánsson;
Giorgi Beridze;Davit Kapanadze;Bruno Guimarães;Rafael Guimarães;Bruno Teixeira;Felipe Teixeira;Rafael Moreira;Bruno Nascimento;Leandro Almeida;
Leandro Barros;Danilo Barbosa;Danilo Teixeira;Rafael Nascimento;Caio Ribeiro;Eduardo Ribeiro;Wesley Ribeiro;Matheus Nascimento;Igor Freitas;Mateus Ribeiro;
Santiago Giménez;Santiago Sosa;Franco Sosa;Santiago Ledesma;Ezequiel Ojeda;Facundo Ojeda;Leandro Cabrera;Leandro Ledesma;Leandro Benítez;Joaquín Sosa;Ignacio Maldonado;
Nicolás Olivera;Sebastián Viera;Martín Olivera;Mathías Olivera;Rodrigo Machado;Emiliano Machado;Andrés Mosquera;Santiago Arango;Andrés Arango;Santiago Mosquera;
Yeison Mosquera;Luis Osorio;Juan Osorio;Carlos Osorio;Daniel Osorio;Luis Mendoza;César Mendoza;Jorge Villanueva;Raúl Orozco;Carlos Restrepo;Daniel Restrepo;
Papa Gaye;Cheikh Ndiaye;Mamadou Fall;Lamine Gaye;Ousmane Sow;Moussa Sow;Osman Sow;Moussa Niang;Mamadou Niang;Mamadou Thiam;Papa Thiam;Lamine Sagna;Pape Thiam;
Moussa Ndiaye;Mamadou Ndiaye;Pape Ndiaye;Papa Ndiaye;Ousmane Ndiaye;Abdoulaye Niang;Ibrahima Niang;Victor Eze;Samuel Okafor;Uche Okafor;Uche Nwosu;Kelechi Nwosu;Obinna Nwosu;
Kevin Danso;Daniel Frimpong;Emmanuel Frimpong;Jeremie Frimpong;John Mensah;Emmanuel Boakye;Richmond Boakye;Kwame Mensah;Kofi Mensah;Emmanuel Agyeman;Joseph Agyeman;Frank Acheampong;
Kwabena Owusu;Francis Boakye;Isaac Boakye;Emmanuel Osei;Emmanuel Mensah;Souleymane Coulibaly;Souleymane Bamba;Adama Coulibaly;Yacouba Coulibaly;Yacouba Bamba;Jean Kouamé;
Hamed Bamba;Souleymane Sangaré;Hamed Konaté;Jean Coulibaly;Franck Zambo;Karim Ziani;Karim Benali;Nabil Benali;Sofiane Cherif;Youssef Idrissi;Samir Ziani;
Daiki Matsuda;Naoki Matsuda;Shinji Okada;Yuto Nakajima;Takumi Shimizu;Yuki Kimura;Kenta Hayashi;Shota Kimura;Shoya Nakajima;
Jun-ho Han;Jae-sung Lim;Hyun-woo Jang;Ji-hoon Kang;Ji-hoon Jang;Woo-jin Choi;Jun-ho Bae;Jun-ho Yoon;Hyun-woo Choi;Jordan Lawson;Lukas Lindemann;
Johan Ekström;Tomáš Oravec;Yuki Okada;Tiago Gouveia;Matías Giménez;Gastón Giménez;Lukas Jäger;Álvaro Montero;Luca Guidi;Philipp Wimmer;
Martin Sedláček;Petr Kolář;Ruslan Babayev;Mateusz Pawlak;Daiki Nakajima;Urs Meier;
Marco Pellegrino;Luca Pellegrino;Luis Rentería;Uroš Nikolić;Simone Santoro;Ondřej Vaněk;Stefan Stanković;Manuel Wimmer;Emre Aksoy;
László Szűcs;Facundo Quiroga;Yuki Hayashi;Luis Villanueva;Santiago Cabrera;Tomáš Vrábel;Víctor Montero
""".replace("\n", "").split(";")}

POSITIONS = [  # code, name, line, places in a squad, pay factor
    ("GK", "Goalkeeper", "Goalkeeper", 3, .70),
    ("SW", "Sweeper", "Defender", 0, .80),
    ("CB", "Centre-back", "Defender", 4, .85),
    ("LB", "Left-back", "Defender", 2, .80),
    ("RB", "Right-back", "Defender", 2, .80),
    ("DM", "Defensive midfielder", "Midfielder", 2, 1.00),
    ("CM", "Central midfielder", "Midfielder", 3, 1.05),
    ("AM", "Attacking midfielder", "Midfielder", 3, 1.25),
    ("LW", "Left winger", "Forward", 2, 1.25),
    ("RW", "Right winger", "Forward", 2, 1.25),
    ("ST", "Striker", "Forward", 2, 1.45),
]

STAFF_ROLES = [  # code, name, department
    ("manager", "Team manager", "Football"),
    ("assistant_manager", "Assistant manager", "Football"),
    ("head_coach", "Head coach", "Football"),
    ("goalkeeping_coach", "Goalkeeping coach", "Football"),
    ("fitness_coach", "Fitness coach", "Football"),
    ("doctor", "Doctor", "Medical"),
    ("physiotherapist", "Physiotherapist", "Medical"),
    ("analyst", "Analyst", "Analysis"),
    ("administrator", "Administrator", "Administration"),
    ("executive", "Executive", "Administration"),
    ("commercial_manager", "Commercial manager", "Commercial"),
    ("finance_officer", "Finance officer", "Finance"),
]
# Role, job title, base salary at an average club. The manager is priced from club income.
CLUB_POSTS = [
    ("manager", "Team Manager", 0), ("assistant_manager", "Assistant Manager", 180_000),
    ("head_coach", "First Team Head Coach", 150_000), ("goalkeeping_coach", "Goalkeeping Coach", 90_000),
    ("fitness_coach", "Fitness Coach", 80_000), ("doctor", "Club Doctor", 120_000),
    ("physiotherapist", "Physiotherapist", 68_000), ("physiotherapist", "Physiotherapist", 60_000),
    ("analyst", "Performance Analyst", 62_000), ("analyst", "Data Analyst", 56_000),
    ("administrator", "Club Secretary", 58_000), ("administrator", "Operations Administrator", 40_000),
    ("commercial_manager", "Commercial Manager", 98_000), ("finance_officer", "Finance Manager", 92_000),
]
ORGANISER_POSTS = (
    [("executive", "Competition Executive", 620_000)] * 4
    + [("commercial_manager", "Partnerships Manager", 210_000)] * 7
    + [("finance_officer", "Finance Manager", 190_000)] * 7
    + [("analyst", "Competition Analyst", 140_000)] * 8
    + [("administrator", "Competition Administrator", 110_000)] * 12
    + [("doctor", "Medical Adviser", 180_000)] * 2
)
# Untidy job titles for D04-Q05: (club, which of its two physiotherapists) -> title as typed.
ODD_PHYSIO_TITLES = {(108, 0): "physio", (208, 1): "Physio - First Team",
                     (302, 0): "Rehabilitation Therapist", (405, 1): None}
FALSE_PHYSIO_CLUB, FALSE_PHYSIO_TITLE = 107, "Physiotherapy Bookings Administrator"  # an administrator

CENTRAL_PARTNERS = [  # id, name, type
    (1, "Tessaly Broadcast Group", "broadcaster"), (2, "Ostravale World Media", "broadcaster"),
    (3, "Quickreel Highlights", "broadcaster"), (4, "Murmurwave Audio", "broadcaster"),
    (5, "Calderhythe Bank", "sponsor"), (6, "Ventrallis Airways", "sponsor"),
    (7, "Norrabrek Watches", "sponsor"), (8, "Pellucio Drinks", "sponsor"),
    (9, "Haldercroft Tyres", "sponsor"), (10, "Ombrelune Hotels", "sponsor"),
    (11, "Zephyrmoot Couriers", "sponsor"), (12, "Tinkerthrupp Toys", "licensee"),
    (13, "Pixelbarrow Games", "licensee"), (14, "Firstlight Orrery", "sponsor"),
    (15, "Marrowfield Solar", "sponsor"),
]
SPONSOR_WORDS = """Abberquill Brantholm Corvessa Dunmarrow Elderwick Fenbrask Galtivar Hollinmere Istravel Jorvanta
Kestrowen Lumivarra Morvantis Nettlecombe Orvandel Pendrossa Quarrendale Rillvane Sundermoss Thornavick Ulverstrand
Vellamore Wrenhallow Yarrowdene Zellimar Ambrosk Bellivane Cindermoor Drovenna Eskavale Farrowmint Glimmerholt
Harrowbeck Ivorstane Junipaxis Kaldermere Larkspire Mistravel Nordavane Oakhasp Palverine Quenbyrook Rostavelle
Silverhithe Tamberlow Umbrelis Vintermoor Wexcombevale Yestermill Zorabelle Ashvarren Brindlecove Copperlaith
Dewhallow Emberwyke Foxgladeorr Greywether Hazelmarch Inkerfell Jadeborne""".split()
SPONSOR_TRADES = ["Insurance", "Energy", "Foods", "Telecom", "Motors", "Paints", "Travel", "Sportswear",
                  "Payments", "Logistics", "Eyewear", "Furniture"]
SPONSORS = [(101 + n, f"{word} {SPONSOR_TRADES[n % len(SPONSOR_TRADES)]}", "sponsor") for n, word in enumerate(SPONSOR_WORDS)]
SUPPLIERS = {
    "travel": ["Swiftkeel Team Travel", "Bluepennon Charters"],
    "accommodation": ["Lanternhouse Stays", "Quayrest Lodging"],
    "catering": ["Copperladle Events", "Saffronbarrow Kitchens"],
    "security": ["Wardenmoor Stewarding", "Stonevigil Guarding"],
    "match_operations": ["Turfwright Matchday", "Pitchlantern Services"],
    "medical": ["Rowancross Medical", "Greenphial Response"],
    "stadium_maintenance": ["Girderwell Estates", "Mossbrick Works"],
    "insurance": ["Hearthshield Underwriting", "Tidemark Cover Mutual"],
    "technology": ["Nodewhistle Systems", "Cobaltfern Software"],
    "broadcast_production": ["Lenscairn Productions", "Outsidelight Trucks"],
    "marketing": ["Paperlantern Creative", "Loudhare Media"],
    "administration": ["Inkwell Ledgerly", "Clerkenvale Services"],
    "equipment": ["Bootroom Supply House", "Laceworth Kit"],
    "event_operations": ["Grandparade Events", "Marqueehollow Staging"],
}
SUPPLIER_ID = {name: 201 + n for n, name in enumerate(name for names in SUPPLIERS.values() for name in names)}

FINANCE_CATEGORIES = [
    # code, name, direction, group, commercial, comparable, source table
    ("broadcast_rights", "Broadcast rights", "income", "broadcast", False, False, "commercial_contract"),
    ("title_sponsorship", "Title sponsorship", "income", "commercial", True, False, "commercial_contract"),
    ("commercial_partnership", "Commercial partnerships", "income", "commercial", True, False, "commercial_contract"),
    ("licensing", "Licensing", "income", "other_income", False, False, "commercial_contract"),
    ("club_sponsorship", "Club sponsorship", "income", "commercial", True, True, "commercial_contract"),
    ("merchandise", "Merchandise", "income", "commercial", True, True, "club_monthly_income"),
    ("domestic_operations", "Domestic operations", "income", "other_income", False, True, "club_monthly_income"),
    ("ticketing", "Ticketing", "income", "matchday", False, False, "ticket_sale"),
    ("broadcast_distribution_received", "Broadcast distribution received", "income", "transfer", False, False, "internal_transfer"),
    ("venue_hire_received", "Venue hire received", "income", "transfer", False, False, "internal_transfer"),
    ("prize_award_received", "Prize award received", "income", "transfer", False, False, "settlement_obligation"),
    ("travel", "Travel", "expense", "match_cost", False, False, "expense"),
    ("accommodation", "Accommodation", "expense", "match_cost", False, False, "expense"),
    ("catering", "Catering", "expense", "match_cost", False, False, "expense"),
    ("security", "Security", "expense", "match_cost", False, False, "expense"),
    ("match_operations", "Match operations", "expense", "match_cost", False, False, "expense"),
    ("medical", "Medical services", "expense", "match_cost", False, False, "expense"),
    ("stadium_maintenance", "Stadium maintenance", "expense", "overhead", False, False, "expense"),
    ("insurance", "Insurance", "expense", "overhead", False, False, "expense"),
    ("technology", "Technology", "expense", "overhead", False, False, "expense"),
    ("broadcast_production", "Broadcast production", "expense", "overhead", False, False, "expense"),
    ("marketing", "Marketing", "expense", "overhead", False, False, "expense"),
    ("administration", "Administration", "expense", "overhead", False, False, "expense"),
    ("equipment", "Equipment", "expense", "overhead", False, False, "expense"),
    ("event_operations", "Event operations", "expense", "overhead", False, False, "expense"),
    ("player_wages", "Player wages", "expense", "employment", False, False, "player_payroll"),
    ("staff_wages", "Staff wages", "expense", "employment", False, False, "staff_payroll"),
    ("official_fees", "Official fees", "expense", "match_cost", False, False, "fixture_official"),
    ("venue_hire_paid", "Venue hire paid", "expense", "transfer", False, False, "internal_transfer"),
    ("broadcast_distribution_paid", "Broadcast distribution paid", "expense", "transfer", False, False, "internal_transfer"),
    ("prize_award_paid", "Prize award paid", "expense", "transfer", False, False, "settlement_obligation"),
]
LABELS = {row[0]: row[1] for row in FINANCE_CATEGORIES}

BUDGET_LINES = [  # category, GBP million, scope note
    ("broadcast_rights", 180, "Four central media agreements, 2026 income only"),
    ("title_sponsorship", 45, "One title sponsor"),
    ("commercial_partnership", 25, "Six partners; excludes the expired launch partner and the 2027 agreement"),
    ("licensing", 4, "Two licensees"),
    ("ticketing", 6, "Net ticket receipts from the neutral final only"),
    ("broadcast_production", 38, "Host pictures, commentary and distribution for 125 matches"),
    ("marketing", 16, "Season campaign and launch events"),
    ("technology", 14, "Video review, data feeds and public website"),
    ("event_operations", "10.5", "Match delivery, including catering and match operations at the final"),
    ("staff_wages", "9.5", "Organiser staff, including employer cost"),
    ("administration", 7, "Offices, legal and audit"),
    ("insurance", 6, "Event cancellation and liability cover"),
    ("security", 5, "Central security plan, including the final"),
    ("travel", 4, "Organiser and official travel"),
    ("accommodation", 3, "Organiser and official accommodation"),
    ("medical", 3, "Central medical service, including the final"),
    ("official_fees", "2.5", "Match officials and video officials"),
    ("venue_hire_paid", "1.5", "Hire of the stadium for the neutral final"),
]

PRIZE_RULES = [  # event, group, description, basis, exclusive group, amount
    ("entry", "participation", "Each eligible entrant", "per_entry", None, 1_500_000),
    ("group_win", "group_result", "Each completed group match won", "per_match", None, 200_000),
    ("group_draw", "group_result", "Each completed group match drawn, paid to both clubs", "per_match", None, 50_000),
    ("group_qualified", "qualification", "Each club finishing first or second in its group", "per_stage", None, 400_000),
    ("r16_appearance", "stage", "Playing in the Round of 16, paid once for two legs", "per_stage", None, 300_000),
    ("qf_appearance", "stage", "Playing in a quarter-final, paid once for two legs", "per_stage", None, 650_000),
    ("sf_appearance", "stage", "Playing in a semi-final, paid once for two legs", "per_stage", None, 1_000_000),
    ("runner_up", "finalist", "Losing finalist", "placement", "final_placing", 2_500_000),
    ("champion", "finalist", "Winner of the final", "placement", "final_placing", 5_000_000),
]
PRIZE = {rule[0]: Decimal(rule[5]) for rule in PRIZE_RULES}
PRIZE_POOL = Decimal("100000000.00")
ADJUSTMENTS = [  # club, amount, reason, evidence, status
    (305, Decimal("-150000.00"), "Late submission of the squad list", "DISC-2026-014", "approved"),
    (403, Decimal("50000.00"), "Contribution to emergency pitch repairs", "OPS-2026-031", "approved"),
    (207, Decimal("-12345.67"), "Recovery of damaged video review equipment", "TECH-2026-008", "approved"),
    (104, Decimal("-75000.00"), "Crowd control charge under appeal", "DISC-2026-021", "proposed"),
]


# =====================================================================
# 3. Competition: draw, results, bracket
# =====================================================================

GROUPS = "ABCDEFGH"
STAGES = ("GROUP", "R16", "QF", "SF", "FINAL")
# Matchday: two pairs of lot numbers, home side first.
GROUP_PATTERN = {1: ((1, 2), (3, 4)), 2: ((2, 3), (4, 1)), 3: ((1, 3), (2, 4)),
                 4: ((3, 1), (4, 2)), 5: ((2, 1), (4, 3)), 6: ((3, 2), (1, 4))}
MATCHDAY_TUESDAY = {1: date(2026, 9, 1), 2: date(2026, 9, 15), 3: date(2026, 9, 29),
                    4: date(2026, 10, 13), 5: date(2026, 10, 20), 6: date(2026, 10, 27)}
# Stage: first tie id, first fixture id, Tuesday of leg 1, Tuesday of leg 2.
KNOCKOUT = {"R16": (21, 2001, date(2026, 11, 3), date(2026, 11, 10)),
            "QF": (31, 3001, date(2026, 11, 17), date(2026, 11, 24)),
            "SF": (41, 4001, date(2026, 12, 1), date(2026, 12, 8))}
BRACKET = {
    "R16": [("1A", "2B"), ("1C", "2D"), ("1E", "2F"), ("1G", "2H"),
            ("1B", "2A"), ("1D", "2C"), ("1F", "2E"), ("1H", "2G")],
    "QF": [("R16-1", "R16-2"), ("R16-3", "R16-4"), ("R16-5", "R16-6"), ("R16-7", "R16-8")],
    "SF": [("QF-1", "QF-2"), ("QF-3", "QF-4")],
}
SHOOTOUT_TIE, CLEAR_WIN_TIE, FINAL_TIE = 22, 25, 51
SHOOTOUT_SCORES = [(5, 4), (4, 3), (4, 2), (3, 2), (5, 3), (6, 5), (3, 1), (7, 6)]


def make_draw() -> dict[str, dict]:
    """Put one club from each pot in each group, never two from one country, then draw lots.

    Each pot is shuffled. Clubs are placed pot by pot, trying groups in order and stepping
    back when a club cannot be placed, so the result is the first valid draw for the seed."""
    stream = Stream("draw")
    order = [club for pot in (1, 2, 3, 4)
             for club in stream.shuffled([c for c in CLUB_IDS if c // 100 == pot])]
    groups: dict[str, list[int]] = {g: [] for g in GROUPS}

    def place(position: int) -> bool:
        if position == len(order):
            return True
        club, filled = order[position], position // 8
        for members in groups.values():
            same_country = any(CLUBS[m]["country"] == CLUBS[club]["country"] for m in members)
            if len(members) == filled and not same_country:
                members.append(club)
                if place(position + 1):
                    return True
                members.pop()
        return False

    require(place(0), "no draw keeps clubs from one country apart")
    return {g: {"clubs": members, "lots": dict(zip(stream.shuffled(members), (1, 2, 3, 4)))}
            for g, members in groups.items()}


def make_strengths() -> dict[int, float]:
    stream = Stream("strength")
    strength = {c: {1: 1.2, 2: .85, 3: .45, 4: .1}[c // 100] + (8 - c % 100) * .02
                + stream.between(-.2, .2) for c in CLUB_IDS}
    strength[DEEP_RUN] += .5
    strength[EARLY_EXIT] -= .2
    return strength


def rank_group(lots: dict[int, int], scores: list[tuple]) -> list[dict]:
    """Group table from (home, away, home goals, away goals) rows, best club first."""
    table = {c: dict(club=c, won=0, drawn=0, lost=0, gf=0, ga=0, lot=lots[c]) for c in sorted(lots)}
    for home, away, hg, ag in scores:
        for club, scored, conceded in ((home, hg, ag), (away, ag, hg)):
            row = table[club]
            row["gf"] += scored
            row["ga"] += conceded
            row["won" if scored > conceded else "drawn" if scored == conceded else "lost"] += 1
    for row in table.values():
        row["gd"] = row["gf"] - row["ga"]
        row["points"] = 3 * row["won"] + row["drawn"]
        row["measures"] = (row["points"], row["gd"], row["gf"])
    ranked = sorted(table.values(), key=lambda r: (-r["points"], -r["gd"], -r["gf"], r["lot"]))
    for place, row in enumerate(ranked, start=1):
        row["place"] = place
        row["by_lot"] = sum(other["measures"] == row["measures"] for other in ranked) > 1
    return ranked


def group_is_wanted(group: str, ranked: list[dict]) -> bool:
    """The teaching conditions for one group."""
    first, second, third, fourth = ranked
    place = {row["club"]: row["place"] for row in ranked}
    if place.get(DEEP_RUN, 1) > 2 or place.get(EARLY_EXIT, 4) < 3:
        return False
    level_points = second["points"] == third["points"]
    if group in "BFD":  # one tie-break each, between second and third only
        if not (level_points and first["points"] > second["points"] and third["points"] > fourth["points"]):
            return False
        if group == "B":
            return second["gd"] != third["gd"]
        if group == "F":
            return second["gd"] == third["gd"] and second["gf"] != third["gf"]
        return second["measures"] == third["measures"]
    return not level_points and not any(row["by_lot"] for row in ranked)


def play(stream: Stream, strength: dict, home: int, away: int, neutral: bool = False) -> tuple[int, int]:
    gap = .5 * (strength[home] - strength[away])
    boost = 0 if neutral else .2
    return stream.poisson(max(.3, 1.3 + boost + gap), 7), stream.poisson(max(.3, 1.3 - boost - gap), 7)


def shootout_score(stream: Stream) -> tuple[int, int]:
    score = stream.pick(SHOOTOUT_SCORES)
    return score[::-1] if stream.chance(.5) else score


def play_groups(draw: dict, stream: Stream, strength: dict) -> tuple[list[dict], dict]:
    fixtures, tables = [], {}
    for number, group in enumerate(GROUPS):
        lots = draw[group]["lots"]
        club_with = {lot: club for club, lot in lots.items()}
        pairs = [(md, club_with[h], club_with[a]) for md in GROUP_PATTERN for h, a in GROUP_PATTERN[md]]
        for _ in range(MAX_TRIES):
            scores = [(h, a, *play(stream, strength, h, a)) for _, h, a in pairs]
            ranked = rank_group(lots, scores)
            if group_is_wanted(group, ranked):
                break
        else:
            raise SeedError(f"group {group}: no acceptable set of results")
        tables[group] = ranked
        wednesday = timedelta(days=number >= 4)  # groups E to H play a day later
        for (md, home, away), (_, _, hg, ag) in zip(pairs, scores):
            fixtures.append(dict(stage="GROUP", group=group, matchday=md, tie=None, leg=None, home=home, away=away,
                                 day=MATCHDAY_TUESDAY[md] + wednesday, hg=hg, ag=ag, shootout=None))
    fixtures.sort(key=lambda f: (f["matchday"], f["group"]))
    for number, fixture in enumerate(fixtures, start=1001):
        fixture["id"] = number
    return fixtures, tables


def play_tie(stream: Stream, strength: dict, tie_id: int, stage: str, one: int, two: int) -> dict:
    """Two legs, drawn again until the design conditions hold. Side 1 is at home second."""
    for _ in range(MAX_TRIES):
        leg_1 = play(stream, strength, two, one)
        leg_2 = play(stream, strength, one, two)
        goals = (leg_1[1] + leg_2[0], leg_1[0] + leg_2[1])
        margin, shootout = goals[0] - goals[1], None
        if tie_id == SHOOTOUT_TIE:
            if margin != 0:
                continue
            shootout = shootout_score(stream)
        elif margin == 0 or (tie_id == CLEAR_WIN_TIE and abs(margin) < 3):
            continue
        side_1_wins = shootout[0] > shootout[1] if shootout else margin > 0
        winner, loser = (one, two) if side_1_wins else (two, one)
        if loser == DEEP_RUN or (stage == "SF" and winner == NEUTRAL_HOST):
            continue
        return dict(legs=(leg_1, leg_2), goals=goals, shootout=shootout, winner=winner, loser=loser)
    raise SeedError(f"tie {tie_id}: no acceptable result")


def play_season(draw: dict, attempt: int) -> dict:
    """One whole season: every result, drawn unit by unit until its conditions hold."""
    stream, strength = Stream(f"results:{attempt}"), make_strengths()
    fixtures, tables = play_groups(draw, stream, strength)
    ties = []
    # Who fills each bracket place, and the day that became known.
    filled = {f"{row['place']}{g}": (row["club"], max(f["day"] for f in fixtures if f["group"] == g))
              for g in GROUPS for row in tables[g][:2]}

    for stage, (first_tie, first_fixture, tuesday_1, tuesday_2) in KNOCKOUT.items():
        slots = BRACKET[stage]
        for slot, sources in enumerate(slots, start=1):
            tie_id = first_tie + slot - 1
            (one, known_1), (two, known_2) = filled[sources[0]], filled[sources[1]]
            tie = play_tie(stream, strength, tie_id, stage, one, two)
            wednesday = timedelta(days=slot > len(slots) // 2)  # second half of the bracket
            common = dict(stage=stage, group=None, matchday=None, tie=tie_id)
            leg_1, leg_2 = tie.pop("legs")
            fixtures.append(dict(common, id=first_fixture + slot - 1, leg=1, home=two, away=one,
                                 day=tuesday_1 + wednesday, hg=leg_1[0], ag=leg_1[1], shootout=None))
            fixtures.append(dict(common, id=first_fixture + len(slots) + slot - 1, leg=2, home=one, away=two,
                                 day=tuesday_2 + wednesday, hg=leg_2[0], ag=leg_2[1], shootout=tie["shootout"]))
            ties.append(dict(tie, id=tie_id, stage=stage, slot=slot, sources=sources, one=one, two=two,
                             known=max(known_1, known_2)))
            filled[f"{stage}-{slot}"] = (tie["winner"], tuesday_2 + wednesday)

    (one, known_1), (two, known_2) = filled["SF-1"], filled["SF-2"]
    for _ in range(MAX_TRIES):
        goals = play(stream, strength, one, two, neutral=True)
        if goals[0] == goals[1]:
            break
    else:
        raise SeedError("final: no drawn score")
    shootout = shootout_score(stream)
    winner, loser = (one, two) if shootout[0] > shootout[1] else (two, one)
    fixtures.append(dict(id=FINAL_FIXTURE, stage="FINAL", group=None, matchday=None, tie=FINAL_TIE, leg=1, home=one,
                         away=two, day=FINAL_DATE, hg=goals[0], ag=goals[1], shootout=shootout))
    ties.append(dict(id=FINAL_TIE, stage="FINAL", slot=1, sources=("SF-1", "SF-2"), one=one, two=two,
                     known=max(known_1, known_2), goals=goals, shootout=shootout, winner=winner, loser=loser))
    fixtures.sort(key=lambda f: f["id"])
    return dict(draw=draw, tables=tables, fixtures=fixtures, ties=ties, attempt=attempt,
                draws=sum(f["stage"] == "GROUP" and f["hg"] == f["ag"] for f in fixtures))


def make_season() -> dict:
    draw = make_draw()
    for attempt in range(1, 101):
        season = play_season(draw, attempt)
        if 18 <= season["draws"] <= 26:
            check_season(season)
            return season
    raise SeedError("no season has 18 to 26 group draws")


def check_season(season: dict) -> None:
    fixtures, ties = season["fixtures"], {t["id"]: t for t in season["ties"]}
    by_stage = {s: [f for f in fixtures if f["stage"] == s] for s in STAGES}
    require([len(by_stage[s]) for s in STAGES] == [96, 16, 8, 4, 1], "fixture counts")
    for earlier, later in zip(STAGES, STAGES[1:]):
        require(max(f["day"] for f in by_stage[earlier]) < min(f["day"] for f in by_stage[later]), f"{later} starts early")
    require(len({(f["home"], f["away"]) for f in by_stage["GROUP"]}) == 96, "repeated group pairing")
    for club in CLUB_IDS:
        require(sum(f["home"] == club for f in by_stage["GROUP"]) == 3, f"{club} home count")
        require(sum(f["away"] == club for f in by_stage["GROUP"]) == 3, f"{club} away count")
        days = [f["day"] for f in fixtures if club in (f["home"], f["away"])]
        require(len(days) == len(set(days)), f"{club} plays twice in a day")
    for group, entry in season["draw"].items():
        require(sorted(c // 100 for c in entry["clubs"]) == [1, 2, 3, 4], f"group {group} pots")
        require(len({CLUBS[c]["country"] for c in entry["clubs"]}) == 4, f"group {group} country clash")
    r16 = [c for t in season["ties"] if t["stage"] == "R16" for c in (t["one"], t["two"])]
    require(len(set(r16)) == 16, "16 different qualifiers")
    require([t["id"] for t in season["ties"] if t["shootout"]] == [SHOOTOUT_TIE, FINAL_TIE], "shootouts")
    require(DEEP_RUN in (ties[FINAL_TIE]["one"], ties[FINAL_TIE]["two"]), "202 must reach the final")
    require(NEUTRAL_HOST not in (ties[FINAL_TIE]["one"], ties[FINAL_TIE]["two"]), "106 must not reach the final")
    require(abs(ties[CLEAR_WIN_TIE]["goals"][0] - ties[CLEAR_WIN_TIE]["goals"][1]) >= 3, "clear aggregate win")


# =====================================================================
# 4. Matches: tickets, attendance, officials, match costs
# =====================================================================

TICKET_CATEGORIES = [("general", "General admission", 1), ("premium", "Premium seating", 2),
                     ("hospitality", "Hospitality package", 3), ("corporate", "Corporate package", 4)]
STAGE_PRICE = {"GROUP": 1.0, "R16": 1.12, "QF": 1.22, "SF": 1.35}
STAGE_DEMAND = {"GROUP": 0, "R16": .02, "QF": .03, "SF": .04}
OFFICIAL_FEES = [("referee", 6000), ("assistant_1", 3000), ("assistant_2", 3000),
                 ("fourth_official", 2000), ("video_official", 2500)]


def sell_tickets(fixtures: list[dict]) -> None:
    """Adds usable capacity, four ticket rows and attendance to every fixture."""
    stream = Stream("tickets")
    packages = {c: (stream.between(2, 2.5), stream.between(5, 7), stream.between(8, 10)) for c in CLUB_IDS}
    for f in fixtures:
        is_final = f["stage"] == "FINAL"
        venue = FINAL_STADIUM if is_final else f["home"]
        club = CLUBS[venue]
        kept = stream.between(.975, 1) if venue in (GATE_LEADER, SMALL_AND_FULL) else stream.between(.925, 1)
        usable = 64000 if is_final else int(club["capacity"] * kept) // 50 * 50
        premium, hospitality, corporate = usable * 11 // 100, usable * 5 // 100, usable * 2 // 100
        seats = [usable - premium - hospitality - corporate, premium, hospitality, corporate]

        # Aim for turnstile attendance, then work back to tickets through no-shows.
        if is_final:
            filled, absent = .955, .018
        elif venue == SMALL_AND_FULL:
            filled, absent = stream.between(.984, .990), stream.between(.002, .005)
        elif venue == GATE_LEADER:
            filled, absent = stream.between(.945, .960), stream.between(.012, .025)
        else:
            filled = min(.935, max(.62, club["fill"] + STAGE_DEMAND[f["stage"]] + stream.between(-.05, .04)))
            absent = stream.between(.010, .045)
        issued_share = filled / (1 - absent)

        if is_final:
            prices = [Decimal(64), Decimal(150), Decimal(400), Decimal(580)]
        else:
            base = min(75.0, club["price"] * STAGE_PRICE[f["stage"]] * stream.between(.97, 1.05))
            general = Decimal(max(56, int(base * 2 + .5))) / 2  # to the nearest 50p, never below 28
            prices = [general] + [Decimal(int(float(general) * m + .5)) for m in packages[venue]]

        rows, issued_total = [], 0
        for (code, _, _), available, price in zip(TICKET_CATEGORIES, seats, prices):
            issued = min(available, int(available * issued_share * stream.between(.997, 1.003)))
            free = int(issued * stream.between(0, .012))
            paid = issued - free
            refunded = int(paid * stream.between(0, .018))
            rows.append(dict(category=code, available=available, sold=paid + refunded, refunded=refunded,
                             free=free, price=money(price)))
            issued_total += issued
        f["usable"], f["tickets"], f["stadium"] = usable, rows, venue
        f["no_shows"] = int(issued_total * absent + .5)
        f["attendance"] = issued_total - f["no_shows"]
        f["owner"] = ORGANISER if is_final else venue
        f["net_receipts"] = total((r["sold"] - r["refunded"]) * r["price"] for r in rows)
        require(0 < f["attendance"] <= usable <= club["capacity"], f"fixture {f['id']}: crowd above capacity")
        require(all(r["sold"] - r["refunded"] + r["free"] <= r["available"] for r in rows), f"fixture {f['id']}: oversold")

    require(5_900_000 <= fixtures[-1]["net_receipts"] <= 6_600_000, "final ticket receipts off target")
    require(sum(sum(r["sold"] for r in f["tickets"]) > f["attendance"] for f in fixtures) >= 5, "no-show examples")


def make_officials(fixtures: list[dict], names: "NameMaker") -> list[tuple]:
    """48 officials. Nobody works twice in a day, or on a match with a club from their country."""
    stream = Stream("officials")
    neutral = ["SUI", "SWE", "DEN", "POL", "CRO", "SRB", "ROU", "HUN", "FIN", "SCO", "IRL", "ISL", "GEO"]
    hosts = sorted({CLUBS[c]["country"] for c in CLUB_IDS})
    countries = stream.shuffled(neutral * 2 + hosts + neutral[:6])
    officials = [(number, names.make(country), country) for number, country in enumerate(countries, start=1)]
    require(len(officials) == 48, "48 officials")
    matches = {o[0]: 0 for o in officials}
    busy = defaultdict(set)
    for f in fixtures:
        barred = {CLUBS[f["home"]]["country"], CLUBS[f["away"]]["country"]}
        free = [o for o in stream.shuffled(officials) if o[2] not in barred and o[0] not in busy[f["day"]]]
        free.sort(key=lambda o: matches[o[0]])  # share the work out
        require(len(free) >= 5, f"fixture {f['id']}: not enough officials")
        f["officials"] = []
        for (role, fee), official in zip(OFFICIAL_FEES, free):
            matches[official[0]] += 1
            busy[f["day"]].add(official[0])
            f["officials"].append((role, official[0], money(fee), min(SETTLEMENT, f["day"] + timedelta(days=9))))
    return officials


# =====================================================================
# 5. People
# =====================================================================

class NameMaker:
    """Full names by country, each used once, none on the block-list."""

    def __init__(self):
        self.lists = {code: (first.split(), last.split()) for code, (_, first, last) in COUNTRIES.items()}
        self.used = set()

    def make(self, country: str) -> str:
        first_names, surnames = self.lists[country]
        stream = Stream(f"name {len(self.used) + 1}")  # one each, so blocking a name changes one person
        for _ in range(MAX_TRIES):
            name = f"{stream.pick(first_names)} {stream.pick(surnames)}"
            if plain(name) not in self.used and plain(name) not in BLOCKED_NAMES:
                self.used.add(plain(name))
                return name
        raise SeedError(f"out of names for {country}")


LEAVER_CLUBS = [101, 103, 106, 108, 202, 204, 206, 208, 301, 303, 305, 308, 401, 403, 404, 407]
MOVER_CYCLE = [107, 201, 301, 403, 108, 208, 206, 305]  # each club's mover joins the next club
LOAN_PLACES = [(207, "CM"), (207, "RW"), (402, "ST")]
# Planted at club 104: the highest, the joint second-highest, and one exactly on the 5m limit.
PLANTED_SALARIES = [("ST", 11_400_000), ("AM", 9_500_000), ("LW", 9_500_000), ("CB", 5_000_000)]


def make_players(names: NameMaker) -> tuple[list[dict], list[dict]]:
    """800 opening places, 16 summer replacements and 8 transfers. Squads stay at 25."""
    stream = Stream("players")
    abroad = [c for c in COUNTRIES for _ in range(3 if c in ("BRA", "ARG", "FRA", "ESP", "POR") else 1)]
    players, contracts = [], []

    def new_player(club: int, position: str) -> dict:
        country = CLUBS[club]["country"] if stream.chance(.42) else stream.pick(abroad)
        age = 17.5 + 17 * (.62 * stream.between(0, 1) + .38 * stream.between(0, 1))  # fewer very young or old
        players.append(dict(id=len(players) + 1, name=names.make(country), country=country, position=position,
                            born=date(2025, 12, 31) - timedelta(days=int(age * 365.25))))
        return players[-1]

    def new_contract(player: dict, club: int, start: date, end: date, weight: float, reserved=False) -> dict:
        contract = dict(player=player["id"], position=player["position"], club=club, start=start, end=end, weight=weight,
                        salary=None, planted=None, loan=False, mover=False, eligible=False, bonus=ZERO, reserved=reserved)
        contracts.append(contract)
        return contract

    def usual_end() -> date:
        return date(stream.whole(2027, 2030), 6, 30)

    for club in CLUB_IDS:
        for position, _, _, places, factor in POSITIONS:
            for _ in range(places):
                player = new_player(club, position)
                start = stream.pick([date(2023, 7, 1), date(2024, 7, 1), date(2025, 7, 1), YEAR_START])
                if club == NEW_ENTITY:
                    start = YEAR_START
                weight = factor * (.30 + 2.4 * stream.between(0, 1) ** 3)  # a few stars, many squad players
                new_contract(player, club, start, usual_end(), weight)

    def reserve(club: int, position: str) -> dict:
        """The first contract at a club and position that has no special job yet."""
        contract = next(c for c in contracts if (c["club"], c["position"]) == (club, position) and not c["reserved"])
        contract["reserved"] = True
        return contract

    for position, salary in PLANTED_SALARIES:
        reserve(HIGH_WAGES, position)["planted"] = money(salary)
    for club, position in LOAN_PLACES:
        reserve(club, position).update(loan=True, start=YEAR_START, end=date(2026, 12, 31))
    for club in LEAVER_CLUBS:
        old = reserve(club, stream.pick(["CB", "CM", "RB", "DM", "LW"]))
        old.update(end=date(2026, 6, 30), start=min(old["start"], date(2025, 7, 1)))
        new_contract(new_player(club, old["position"]), club, date(2026, 7, 1), usual_end(),
                     old["weight"] * stream.between(.9, 1.2), reserved=True)
    # Eight attacking midfielders change clubs on 1 September in a closed circle.
    leaving = [reserve(club, "AM") for club in MOVER_CYCLE]
    for old, club in zip(leaving, MOVER_CYCLE[1:] + MOVER_CYCLE[:1]):
        old.update(end=date(2026, 8, 31), mover=True)
        new_contract(players[old["player"] - 1], club, date(2026, 9, 1), date(2030, 6, 30), old["weight"], reserved=True)["mover"] = True

    for number, contract in enumerate(contracts, start=1):
        contract["id"] = number
        contract["eligible"] = stream.chance(.7) and not contract["loan"]
        contract["bonus_factor"] = stream.between(.7, 1.3)

    require(len(players) == 816 and len(contracts) == 824, "816 players and 824 contracts")
    for month in range(1, 13):
        for club in CLUB_IDS:
            for day in (date(2026, month, 1), month_end(2026, month)):
                squad = [c["player"] for c in contracts if c["club"] == club and c["start"] <= day <= c["end"]]
                require(len(squad) == 25 == len(set(squad)), f"{club} squad on {day}")
    return players, contracts


def make_staff(names: NameMaker) -> tuple[list[tuple], list[dict]]:
    stream = Stream("staff")
    staff, contracts = [], []

    def hire(employer: int, country: str, role: str, title, salary: Decimal, start: date, end=None) -> None:
        staff.append((len(staff) + 1, names.make(country)))
        contracts.append(dict(id=len(contracts) + 1, staff=len(staff), employer=employer, role=role, title=title,
                              start=start, end=end, salary=salary))

    for club in CLUB_IDS:
        info, physios = CLUBS[club], 0
        level = .55 + info["income"] / 110
        for role, title, base in CLUB_POSTS:
            start = YEAR_START if club == NEW_ENTITY else date(stream.whole(2021, 2025), stream.whole(1, 12), 1)
            salary, end, country = round_to(base * level * stream.between(.9, 1.12), 500), None, info["country"]
            if role == "manager":
                salary = round_to(max(150_000.0, info["income"] * 1_000_000 * stream.between(.015, .022)), 10_000)
                if stream.chance(.5):
                    country = stream.pick(["ESP", "GER", "POR", "ITA", "NED"])
                if club == MANAGER_CHANGE_CLUB:
                    # 744,000 a year is 2,000 a day in October, so the split month is easy to follow.
                    salary, end = money(744_000), date(2026, 10, 14)
            if role == "physiotherapist":
                title = ODD_PHYSIO_TITLES.get((club, physios), title)
                physios += 1
            if club == FALSE_PHYSIO_CLUB and title == "Operations Administrator":
                title = FALSE_PHYSIO_TITLE
            hire(club, country, role, title, salary, start, end)
    for number, (role, title, base) in enumerate(ORGANISER_POSTS):
        hire(ORGANISER, list(COUNTRIES)[number % 29], role, title, round_to(base * stream.between(.88, 1.12), 1_000),
             date(2025, stream.whole(1, 12), 1))
    hire(MANAGER_CHANGE_CLUB, "ITA", "manager", "Team Manager", money(930_000), date(2026, 10, 15))
    require(len(staff) == 489, "489 staff")
    return staff, contracts


# ---- Payroll, worked out privately. File 08 does the same in SQL. ----

def base_pay(salary: Decimal, month: int, start: date, end: date | None) -> Decimal | None:
    """Pay for one month of 2026, or None when the contract does not touch the month.

    A full month is a difference of cumulative amounts, each rounded half up, so twelve
    months always add up to the salary. A part month is shared out by calendar days."""
    first, last = date(2026, month, 1), month_end(2026, month)
    begin, finish = max(first, start), min(last, end or last)
    if begin > finish:
        return None
    full = money(salary * month / 12) - money(salary * (month - 1) / 12)
    days = (finish - begin).days + 1
    return full if days == last.day else money(full * days / last.day)


def payroll_rows(contracts: list[dict], wins: dict[int, list[date]], staff: bool) -> list[dict]:
    rows = []
    for c in contracts:
        if c["salary"] is None:
            continue
        club = c["employer"] if staff else c["club"]
        is_manager = staff and c["role"] == "manager"
        per_win = (MANAGER_WIN_BONUS if is_manager else ZERO) if staff else c["bonus"]
        for month in range(1, 13):
            base = base_pay(c["salary"], month, c["start"], c["end"])
            if base is None:
                continue
            won = sum(d.month == month and c["start"] <= d <= (c["end"] or d) for d in wins.get(club, ()))
            leaving = is_manager and club == MANAGER_CHANGE_CLUB and c["end"] is not None and month == 10
            bonus, one_off = per_win * won, MANAGER_CHANGE_ONE_OFF if leaving else ZERO
            employer = money(EMPLOYER_RATE * (base + bonus + one_off))
            rows.append(dict(contract=c["id"], club=club, month=month, base=base, bonus=bonus, one_off=one_off,
                             employer=employer, total=base + bonus + one_off + employer,
                             paid=date(2026, month, 23 if month == 12 else 25)))
    return rows


HIGH_WIN_BONUS = {DEEP_RUN: 50_000, WEAK_CASH: 58_000}  # success costs these two clubs dearly


def round_salary(value: float) -> Decimal:
    return round_to(value, 10_000 if value >= 1_000_000 else 5_000 if value >= 250_000 else 1_000)


def set_player_pay(club: int, contracts: list[dict], gross_budget: Decimal, wins: int) -> None:
    """Sets win bonuses, then salaries, so that one club's 2026 player pay meets its budget."""
    mine = [c for c in contracts if c["club"] == club and not c["loan"]]
    for c in mine:
        months = sum(base_pay(Decimal(1200), m, c["start"], c["end"]) is not None for m in range(1, 13))
        c["year_share"] = Decimal(months) / 12
        if c["eligible"]:
            per_win = HIGH_WIN_BONUS.get(club, float(gross_budget) / 25 * .006)
            c["bonus"] = round_to(min(60_000.0, max(2_000.0, per_win * c["bonus_factor"])), 500)
        c["salary"] = c["planted"]
    free = [c for c in mine if c["planted"] is None]
    fixed = total(c["planted"] * c["year_share"] for c in mine if c["planted"])
    target = float(gross_budget - fixed - total(c["bonus"] * wins * c["year_share"] for c in mine))

    # The floor and ceiling move the total, so settle the scale by repetition.
    floor, ceiling = 60_000, 9_000_000 if club == HIGH_WAGES else 14_000_000
    scale = target / sum(c["weight"] * float(c["year_share"]) for c in free)
    for _ in range(60):
        scale *= target / sum(min(ceiling, max(floor, c["weight"] * scale)) * float(c["year_share"]) for c in free)
    taken = {c["planted"] for c in mine if c["planted"]}
    for c in free:
        salary = round_salary(min(ceiling, max(floor, c["weight"] * scale)))
        # 5m belongs to one planted player, and nobody else at 104 shares a salary.
        while salary == 5_000_000 or (club == HIGH_WAGES and salary in taken):
            salary -= 10_000
        taken.add(salary)
        c["salary"] = salary
        require(floor <= salary <= 14_000_000, f"salary out of range at {club}")


# =====================================================================
# 6. Club and organiser finance
# =====================================================================

def recognised(contract: dict, year: int) -> Decimal:
    """Contract income for one year under even monthly recognition. Cumulative rounding
    makes the months in between cancel out, so only the two ends matter."""
    def cumulative(month: int) -> Decimal:
        k = min(contract["months"], max(0, month - month_index(contract["start"])))
        return money(contract["value"] * k / contract["months"])

    return cumulative((year + 1) * 12) - cumulative(year * 12)


class ContractBook:
    """Commercial contracts with their schedules and receipts."""

    def __init__(self):
        self.contracts, self.instalments, self.receipts = [], [], []

    def sign(self, number, ref, owner, partner, category, start, months, value, signed, dues, framework=None) -> dict:
        contract = dict(id=number, ref=ref, owner=owner, partner=partner, category=category, framework=framework,
                        signed=signed, start=start, months=months, end=add_months(start, months) - timedelta(days=1),
                        value=money(value), dues=[])
        self.contracts.append(contract)
        part = money(contract["value"] / len(dues))
        for n, due in enumerate(dues, start=1):
            amount = part if n < len(dues) else contract["value"] - part * (len(dues) - 1)
            issued = max(signed, due - timedelta(days=30))
            contract["dues"].append(dict(id=len(self.instalments) + 1, contract=number, owner=owner, partner=partner, number=n,
                                         ref=f"INV-{ref}-{n:02d}", due=due, amount=amount, received=ZERO,
                                         issued=issued if issued <= SETTLEMENT else None))
            self.instalments.append(contract["dues"][-1])
        return contract

    def bank(self, owner, partner, instalment_id, day, amount, note) -> None:
        require(day <= SETTLEMENT, "receipt after the cut-off")
        number = len(self.receipts) + 1
        self.receipts.append(dict(id=number, ref=f"RCPT-{number:05d}", owner=owner, partner=partner,
                                  instalment=instalment_id, day=day, amount=money(amount), note=note))

    def receive(self, instalment, day, amount, note=None) -> None:
        instalment["received"] += amount
        require(instalment["received"] <= instalment["amount"], f"{instalment['ref']} over-received")
        self.bank(instalment["owner"], instalment["partner"], instalment["id"], day, amount, note)

    def owned_by(self, owner: int) -> list[dict]:
        return [c for c in self.contracts if c["owner"] == owner]


def organiser_contracts(book: ContractBook) -> None:
    d, july = date, date(2026, 7, 1)
    rows = [  # number (also the partner), category, start, months, GBP million, signed, due dates
        (1, "broadcast_rights", july, 6, 96, d(2026, 3, 16), [d(2026, 7, 15), d(2026, 10, 1), d(2026, 12, 15)]),
        (2, "broadcast_rights", july, 24, 240, d(2026, 2, 20), [add_months(d(2026, 7, 15), 3 * k) for k in range(8)]),
        (3, "broadcast_rights", july, 6, 18, d(2026, 4, 8), [d(2026, 8, 3), d(2026, 11, 2)]),
        (4, "broadcast_rights", july, 6, 6, d(2026, 5, 11), [d(2026, 8, 10), d(2026, 11, 10), d(2027, 1, 10)]),
        (5, "title_sponsorship", july, 6, 45, d(2026, 1, 30), [d(2026, 7, 10), d(2026, 9, 10), d(2026, 11, 10)]),
        (6, "commercial_partnership", july, 6, 6, d(2026, 4, 1), [d(2026, 7, 20), d(2026, 10, 20)]),
        (7, "commercial_partnership", july, 6, 5, d(2026, 4, 22), [d(2026, 7, 24), d(2026, 10, 23)]),
        (8, "commercial_partnership", july, 6, "4.5", d(2026, 5, 5), [d(2026, 7, 31), d(2026, 9, 30), d(2026, 11, 30)]),
        (9, "commercial_partnership", july, 6, 4, d(2026, 5, 18), [d(2026, 7, 15), d(2026, 9, 15), d(2026, 11, 16), d(2027, 1, 15)]),
        (10, "commercial_partnership", july, 6, "3.5", d(2026, 6, 2), [d(2026, 8, 14), d(2026, 11, 13)]),
        (11, "commercial_partnership", july, 6, 2, d(2026, 6, 15), [d(2026, 9, 4)]),
        (12, "licensing", july, 6, "2.5", d(2026, 5, 27), [add_months(d(2026, 9, 11), k) for k in range(5)]),
        (13, "licensing", july, 6, "1.5", d(2026, 6, 9), [d(2026, 8, 28), d(2026, 12, 4)]),
        (14, "commercial_partnership", d(2025, 1, 1), 12, 2, d(2024, 11, 18), [d(2025, 2, 3), d(2025, 8, 4)]),
        (15, "commercial_partnership", d(2027, 1, 1), 12, 8, d(2026, 11, 20), [add_months(d(2027, 1, 20), 3 * k) for k in range(4)]),
    ]
    for number, category, start, months, value, signed, dues in rows:
        contract = book.sign(number, f"VL-C-{number:04d}", ORGANISER, number, category, start, months, millions(value), signed, dues)
        for item in contract["dues"]:
            which = (number, item["number"])
            if item["due"] > SETTLEMENT or which == (8, 3):  # not due yet, or 1.5m overdue
                continue
            if which == (1, 1):  # one instalment, two receipts
                book.receive(item, d(2026, 7, 15), millions(20), "First of two")
                book.receive(item, d(2026, 7, 29), millions(12), "Second of two")
            elif which == (1, 3):  # 26m of 32m, so 6m overdue
                book.receive(item, d(2026, 12, 17), millions(26), "Part payment; balance promised")
            else:
                book.receive(item, item["due"] + timedelta(days=(number * 3 + item["number"]) % 9), item["amount"])


JAN_2025, JUL_2025 = date(2025, 1, 1), date(2025, 7, 1)
FRAMEWORK_CLUBS, FRAMEWORK_REF = (108, 207, 403), "FW-2025-01"
TWIN_CLUB, ENDS_IN_NOVEMBER, STARTS_IN_JANUARY = 203, 201, 206
ON_ACCOUNT = [(103, 250_000, date(2026, 12, 9)), (208, 75_000, date(2026, 11, 20)), (401, 40_000, date(2026, 12, 14))]


def sponsorship_plan(club: int, stream: Stream) -> list[tuple]:
    """Contracts for one club: start, months, share of the 2026 target per year, months between
    instalments, and who pays ('new', 'framework' or 'same' as the contract before)."""
    often = stream.pick([3, 3, 6])
    if club == NEW_ENTITY:
        return [(YEAR_START, 24, .65, 3, "new"), (YEAR_START, 12, .35, 3, "new")]
    if club == UNDISCLOSED:
        return [(YEAR_START, 36, .50, 3, "new"), (YEAR_START, 24, .30, 3, "new"), (YEAR_START, 12, .20, 6, "new")]
    if club == TWIN_CLUB:  # the last two differ only in the partner
        return [(JAN_2025, 36, .40, 3, "new"), (JUL_2025, 24, .24, 3, "new"),
                (JAN_2025, 24, .18, 3, "new"), (JAN_2025, 24, .18, 3, "new")]
    plan = [(JAN_2025, 36, .42, 3, "new"), (JUL_2025, 24, .26, 3, "new"),
            (JAN_2025, 24, .20, often, "framework" if club in FRAMEWORK_CLUBS else "new")]
    if club == ENDS_IN_NOVEMBER:
        plan.append((date(2025, 12, 1), 12, .12, 3, "new"))
    else:  # an expired one-year deal and its renewal
        plan += [(JAN_2025, 12, .108, often, "new"), (YEAR_START, 12, .12, often, "same")]
    if club == STARTS_IN_JANUARY:
        plan.append((date(2027, 1, 1), 24, .10, 3, "new"))
    return plan


def club_contracts(book: ContractBook, targets: dict[int, Decimal]) -> None:
    """Sponsorship for 31 clubs. The contracts get close to the 2026 target, not exactly to it."""
    stream = Stream("sponsorship")
    framework_sponsor, *others = [row[0] for row in SPONSORS]
    queue, number = [], 100
    for club in CLUB_IDS:
        if club == NO_SPONSOR:
            continue
        plan = [(JAN_2025, 36, 1, 6, "new")] if club == LOW_SPONSOR else sponsorship_plan(club, stream)
        taken = []
        for n, (start, months, share, every, payer) in enumerate(plan, start=1):
            if payer == "framework":
                partner = framework_sponsor
            elif payer == "same":
                partner = taken[-1]
            else:
                partner = None
                while partner is None or partner in taken:  # never the same sponsor twice by accident
                    queue = queue or stream.shuffled(others)
                    partner = queue.pop()
            taken.append(partner)
            number += 1
            value = round_to(targets[club] * Decimal(repr(share)) * months / 12, 10_000)
            first_due = start + timedelta(days=stream.whole(9, 27))
            book.sign(number, f"CL{club}-C-{n:02d}", club, partner, "club_sponsorship", start, months, value,
                      start - timedelta(days=stream.whole(35, 120)), [add_months(first_due, k) for k in range(0, months, every)],
                      FRAMEWORK_REF if payer == "framework" else None)


def club_receipts(book: ContractBook) -> None:
    """Sponsors pay up to 24 days late. A few pay in parts; those of 204 stopped paying in July."""
    stream = Stream("receipts")
    for item in book.instalments:
        if item["owner"] == ORGANISER or item["due"] > SETTLEMENT:
            continue
        if item["owner"] == WEAK_CASH and item["due"] >= date(2026, 7, 1):
            continue
        day = item["due"] + timedelta(days=stream.whole(0, 24))
        if day > SETTLEMENT:
            continue  # due in the last weeks and still outstanding
        if item["due"] >= date(2026, 10, 1) and stream.chance(.05):
            book.receive(item, day, money(item["amount"] * 6 / 10), "Part payment")
        elif stream.chance(.16):
            half, second_day = money(item["amount"] / 2), day + timedelta(days=stream.whole(7, 20))
            book.receive(item, day, half, "First of two")
            if second_day <= SETTLEMENT:
                book.receive(item, second_day, item["amount"] - half, "Second of two")
        else:
            book.receive(item, day, item["amount"])
    for club, amount, day in ON_ACCOUNT:
        book.bank(club, book.owned_by(club)[0]["partner"], None, day, amount,
                  "Payment on account, not yet matched to an instalment")


# January to December.
DOMESTIC_SEASON = [1.10, 1.10, 1.12, 1.10, 1.08, .50, .45, .92, 1.10, 1.14, 1.10, 1.12]
MERCHANDISE_SEASON = [.75, .75, .80, .80, .85, .80, 1.00, 1.80, 1.05, .90, 1.05, 1.90]
ORGANISER_SEASON = [4, 4, 5, 5, 6, 7, 9, 10, 13, 13, 12, 12]
MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
          "November", "December"]
EXACT_2025_REVENUE = {205: Decimal("50000000.00"), 204: Decimal("50000000.01"),
                      302: Decimal("30000000.00"), 304: Decimal("29999999.99")}


def income_plan(tickets: dict[int, Decimal]) -> dict[int, dict]:
    """How each club's 2026 income target splits between its streams."""
    stream, plan = Stream("income mix"), {}
    for club in CLUB_IDS:
        target = millions(CLUBS[club]["income"])
        gate = float(tickets[club] / target)
        merchandise, domestic = stream.between(.09, .15), stream.between(.48, .56)
        sponsorship = min(.34, max(.16, 1 - merchandise - domestic - gate))
        merchandise = max(.085, min(merchandise, 1 - .46 - gate - sponsorship))
        if club == COMMERCIAL_LEADER:
            sponsorship, merchandise = 85 / 220, 36 / 220
        elif club == LOW_SPONSOR:
            sponsorship = .6 / CLUBS[club]["income"]
        elif club == NO_SPONSOR:
            sponsorship = 0.0
        plan[club] = dict(target=target, sponsorship=round_to(float(target) * sponsorship, 10_000),
                          merchandise=money(float(target) * merchandise))
    return plan


def monthly_income(plan: dict, tickets: dict, book: ContractBook) -> dict[tuple, Decimal]:
    """Merchandise and domestic operations: (club, year, month, category) -> amount."""
    stream, rows = Stream("monthly income"), {}
    sponsorship = {(club, year): total(recognised(c, year) for c in book.owned_by(club))
                   for club in CLUB_IDS for year in (2025, 2026)}
    no_rows = {(UNDISCLOSED, 2026): 8, (NO_SPONSOR, 2026): 6}  # one missing return, one nil return

    def spread(club, year, category, amount, season) -> None:
        months = [m for m in range(1, 13) if m != no_rows.get((club, year))]
        weights = [season[m - 1] * stream.between(.94, 1.06) for m in months]
        for month, part in zip(months, split_total(amount, weights)):
            rows[club, year, month, category] = part

    for club in CLUB_IDS:
        merchandise = plan[club]["merchandise"]
        domestic = plan[club]["target"] - tickets[club] - sponsorship[club, 2026] - merchandise
        growth = [Decimal(repr(round(stream.between(1.03, 1.14), 4))) for _ in range(2)]
        if club not in (NEW_ENTITY, UNDISCLOSED):
            before = money(merchandise / growth[0]), money(domestic / growth[1])
            if club in EXACT_2025_REVENUE:
                before = before[0], EXACT_2025_REVENUE[club] - before[0] - sponsorship[club, 2025]
            spread(club, 2025, "merchandise", before[0], MERCHANDISE_SEASON)
            spread(club, 2025, "domestic_operations", before[1], DOMESTIC_SEASON)
        spread(club, 2026, "merchandise", merchandise, MERCHANDISE_SEASON)
        spread(club, 2026, "domestic_operations", domestic, DOMESTIC_SEASON)

    # The planted income tie: any difference goes into April domestic operations.
    def external(club: int) -> Decimal:
        return tickets[club] + sponsorship[club, 2026] + total(v for k, v in rows.items() if k[:2] == (club, 2026))

    rows[INCOME_TIE[1], 2026, 4, "domestic_operations"] += external(INCOME_TIE[0]) - external(INCOME_TIE[1])
    require(len(rows) == 1484, f"club_monthly_income has {len(rows)} rows")
    require(min(rows.values()) > 0, "monthly income must be positive")
    return rows


OVERHEADS = [("administration", 30), ("stadium_maintenance", 21), ("marketing", 17),
             ("technology", 12), ("insurance", 10), ("equipment", 10)]
ORGANISER_COSTS = [  # GBP million; broadcast production is the balancing line
    ("marketing", "15.7"), ("technology", "13.8"), ("event_operations", "10.0"), ("administration", "6.9"),
    ("insurance", "5.9"), ("security", "4.7"), ("travel", "3.9"), ("accommodation", "2.9"), ("medical", "2.9")]
ORGANISER_COST_TOTAL, ORGANISER_UNPAID = Decimal("118400000.00"), Decimal("6400000.00")


class Expenses:
    """Operating costs and their payments."""

    def __init__(self):
        self.rows, self.payments = [], []
        self._suppliers = Stream("suppliers")

    def add(self, owner, category, day, amount, description, fixture=None) -> dict:
        row = dict(id=len(self.rows) + 1, owner=owner, category=category, day=day, amount=amount, description=description,
                   fixture=fixture, partner=SUPPLIER_ID[self._suppliers.pick(SUPPLIERS[category])])
        self.rows.append(row)
        return row

    def pay(self, row: dict, day: date, amount: Decimal) -> None:
        require(row["day"] <= day <= SETTLEMENT and amount > 0, "payment date or amount")
        self.payments.append(dict(expense=row["id"], owner=row["owner"], day=day, amount=amount))

    def total(self, owner: int) -> Decimal:
        return total(r["amount"] for r in self.rows if r["owner"] == owner)


def club_overheads(costs: Expenses, income: dict) -> None:
    stream = Stream("overheads")
    for club in CLUB_IDS:
        budget = money(income[club, 2026] * Decimal(repr(CLUBS[club]["over"])))
        parts = split_total(budget, [w * stream.between(.85, 1.15) for _, w in OVERHEADS])
        monthly = [split_total(part, [stream.between(.86, 1.14) for _ in MONTHS]) for part in parts]
        for m, month in enumerate(MONTHS):
            for (category, _), amounts in zip(OVERHEADS, monthly):
                costs.add(club, category, date(2026, m + 1, stream.whole(1, 27)), amounts[m], f"{LABELS[category]}, {month} 2026")


def match_costs(fixtures: list[dict]) -> list[tuple]:
    """Four hosting costs a match, for the ticket owner, and travel for whoever travels."""
    stream, rows = Stream("match costs"), []
    for f in fixtures:
        seats = f["usable"]
        hosting = [("security", 12_000 + seats * stream.between(2.9, 3.5)),
                   ("catering", 6_000 + seats * stream.between(2.2, 2.8)),
                   ("match_operations", 38_000 + seats * stream.between(2.1, 2.6)),
                   ("medical", 7_000 + seats * stream.between(.35, .50))]
        for category, amount in hosting:
            rows.append((f["owner"], category, f["day"], money(amount), f"{LABELS[category]}, fixture {f['id']}", f["id"]))
        for club in ([f["home"], f["away"]] if f["stage"] == "FINAL" else [f["away"]]):
            size = 1.6 if club == DEEP_RUN else .6 + CLUBS[club]["income"] / 250
            for category, low, high in (("travel", 55_000, 130_000), ("accommodation", 22_000, 48_000)):
                rows.append((club, category, f["day"] - timedelta(days=1), money(stream.between(low, high) * size),
                             f"{LABELS[category]}, fixture {f['id']}", f["id"]))
    return rows


def organiser_costs(costs: Expenses, other_costs: Decimal) -> None:
    """Exactly 118.4m recognised, 6.4m of it unpaid. other_costs = wages, fees, hire and the final."""
    stream = Stream("organiser costs")
    lines = [(category, millions(value)) for category, value in ORGANISER_COSTS]
    lines.insert(0, ("broadcast_production", ORGANISER_COST_TOTAL - other_costs - total(v for _, v in lines)))
    require(millions(34) < lines[0][1] < millions(42), f"broadcast production {lines[0][1]}")
    monthly = {c: split_total(v, [w * stream.between(.93, 1.07) for w in ORGANISER_SEASON]) for c, v in lines}
    unpaid = ORGANISER_UNPAID
    for m, month in enumerate(MONTHS):
        for category, _ in lines:
            row = costs.add(ORGANISER, category, date(2026, m + 1, stream.whole(3, 20)), monthly[category][m],
                            f"{LABELS[category]}, {month} 2026")
            if month != "December":
                costs.pay(row, min(SETTLEMENT, row["day"] + timedelta(days=stream.whole(5, 35))), row["amount"])
                continue
            # Leave December bills open, in order, until 6.4m is outstanding. One is part paid.
            still_open = min(unpaid, row["amount"])
            unpaid -= still_open
            if still_open < row["amount"]:
                costs.pay(row, date(2026, 12, 23), row["amount"] - still_open)
    require(unpaid == 0, "organiser unpaid costs")


def pay_club_expenses(costs: Expenses) -> None:
    """Paid 0 to 45 days later. Some late-year bills are still open; some are paid in two parts."""
    stream = Stream("payments")
    for row in costs.rows:
        if row["owner"] == ORGANISER or (row["day"] >= date(2026, 10, 1) and stream.chance(.095)):
            continue
        latest = min(SETTLEMENT, row["day"] + timedelta(days=45))
        day = row["day"] + timedelta(days=stream.whole(0, (latest - row["day"]).days))
        if stream.chance(.04):
            part = money(row["amount"] * 6 / 10)
            costs.pay(row, day, part)
            costs.pay(row, min(latest, day + timedelta(days=stream.whole(5, 21))), row["amount"] - part)
        else:
            costs.pay(row, day, row["amount"])


def broadcast_shares(points: dict[int, int]) -> dict[int, Decimal]:
    """60 per cent even, 40 per cent by group points; spare pennies to the largest remainders."""
    pool, all_points = int(BROADCAST_POOL * 100), sum(points.values())
    exact = {c: Fraction(pool * 60, 100 * len(points)) + Fraction(pool * 40 * p, 100 * all_points) for c, p in points.items()}
    pence = {c: math.floor(v) for c, v in exact.items()}
    spare = pool - sum(pence.values())
    require(0 < spare < len(points), "the broadcast lesson needs leftover pennies")
    for club in sorted(exact, key=lambda c: (pence[c] - exact[c], c))[:spare]:
        pence[club] += 1
    return {c: money(Decimal(p) / 100) for c, p in pence.items()}


def club_cash(fixtures, book, monthly, costs, payroll, shares, operating_cost) -> tuple[dict, dict]:
    """Opening cash that keeps every club solvent all year and leaves 204 short at the close."""
    stream, moves = Stream("opening cash"), defaultdict(lambda: defaultdict(lambda: ZERO))
    for r in book.receipts:
        if r["day"] >= YEAR_START:
            moves[r["owner"]][r["day"]] += r["amount"]
    for (club, year, month, _), amount in monthly.items():
        if year == 2026:
            moves[club][close_date(2026, month)] += amount
    for f in fixtures:
        moves[f["owner"]][f["day"]] += f["net_receipts"]
    for p in costs.payments:
        moves[p["owner"]][p["day"]] -= p["amount"]
    for r in payroll:
        moves[r["club"]][r["paid"]] -= r["total"]
    for club in CLUB_IDS:
        moves[club][date(2026, 12, 11)] += shares[club]
    moves[NEUTRAL_HOST][date(2026, 12, 21)] += VENUE_HIRE

    opening, closing = {ORGANISER: millions(40)}, {}
    for club in CLUB_IDS:
        running = lowest = ZERO
        for day in sorted(moves[club]):
            running += moves[club][day]
            lowest = min(lowest, running)
        need = 50_000 - lowest
        if club != WEAK_CASH:
            months_of_costs = Decimal(repr(stream.between(1.3, 3.5)))
            need = max(need, operating_cost[club] / 12 * months_of_costs - running)
        opening[club] = round_to(need + 5_000, 10_000)
        closing[club] = opening[club] + running
    return opening, closing


def build_finance(season: dict, players: list, staff: list) -> dict:
    """Income first, then costs sized to income, then cash."""
    fixtures = season["fixtures"]
    tickets = {c: total(f["net_receipts"] for f in fixtures if f["owner"] == c) for c in [ORGANISER] + CLUB_IDS}
    wins = defaultdict(list)  # wins on goals; a shootout win does not count
    for f in fixtures:
        if f["hg"] != f["ag"]:
            wins[f["home"] if f["hg"] > f["ag"] else f["away"]].append(f["day"])

    plan, book = income_plan(tickets), ContractBook()
    organiser_contracts(book)
    club_contracts(book, {c: plan[c]["sponsorship"] for c in CLUB_IDS})
    club_receipts(book)
    monthly = monthly_income(plan, tickets, book)
    streams = {}
    for club in CLUB_IDS:
        for year in (2025, 2026):
            streams[club, year] = {
                "club_sponsorship": total(recognised(c, year) for c in book.owned_by(club)),
                "merchandise": total(v for k, v in monthly.items() if k[:2] == (club, year) and k[3] == "merchandise"),
                "domestic_operations": total(v for k, v in monthly.items() if k[:2] == (club, year) and k[3] == "domestic_operations"),
                "ticketing": tickets[club] if year == 2026 else ZERO}
    income = {key: total(parts.values()) for key, parts in streams.items()}

    staff_pay = payroll_rows(staff, wins, staff=True)
    staff_total = {c: total(r["total"] for r in staff_pay if r["club"] == c) for c in [ORGANISER] + CLUB_IDS}
    fees = total(o[2] for f in fixtures for o in f["officials"])
    costs, on_matches = Expenses(), match_costs(fixtures)
    club_overheads(costs, income)
    organiser_costs(costs, staff_total[ORGANISER] + fees + VENUE_HIRE + total(m[3] for m in on_matches if m[0] == ORGANISER))
    first_match_row = len(costs.rows) + 1  # file 05 holds the rows before this one, file 06 the rest
    for entry in on_matches:
        row = costs.add(*entry)
        if row["owner"] == ORGANISER:
            costs.pay(row, date(2026, 12, 23), row["amount"])
    pay_club_expenses(costs)

    # Player pay: whatever brings employment cost to its target share of income.
    operating_cost = {}
    for club in CLUB_IDS:
        budget = income[club, 2026] * Decimal(repr(CLUBS[club]["pay"]))
        if club == COST_TIE[1]:
            budget = operating_cost[COST_TIE[0]] - costs.total(club)
        set_player_pay(club, players, (budget - staff_total[club]) / (1 + EMPLOYER_RATE), len(wins[club]))
        pay = payroll_rows([c for c in players if c["club"] == club], wins, staff=False)
        operating_cost[club] = costs.total(club) + staff_total[club] + total(r["total"] for r in pay)
    # The planted cost tie: what salary rounding left over goes into April administration.
    # It holds only because Python rounds each payroll row half up, as PostgreSQL does.
    difference = operating_cost[COST_TIE[0]] - operating_cost[COST_TIE[1]]
    april = next(r for r in costs.rows if (r["owner"], r["category"], r["day"].month) == (COST_TIE[1], "administration", 4))
    require(abs(difference) < april["amount"] / 3, f"cost tie needs an April adjustment of {difference}")
    april["amount"] += difference
    [p for p in costs.payments if p["expense"] == april["id"]][-1]["amount"] += difference
    operating_cost[COST_TIE[1]] += difference

    costs.payments.sort(key=lambda p: (p["expense"], p["day"]))
    for number, payment in enumerate(costs.payments, start=1):
        payment["id"] = number
    player_pay = payroll_rows(players, wins, staff=False)
    points = {row["club"]: row["points"] for table in season["tables"].values() for row in table}
    shares = broadcast_shares({c: points[c] for c in CLUB_IDS})
    opening, closing = club_cash(fixtures, book, monthly, costs, player_pay + staff_pay, shares, operating_cost)
    return dict(tickets=tickets, wins=wins, book=book, monthly=monthly, streams=streams, income=income, costs=costs,
                first_match_row=first_match_row, staff_pay=staff_pay, player_pay=player_pay, staff_total=staff_total,
                fees=fees, operating_cost=operating_cost, shares=shares, opening=opening, closing=closing)


def make_disclosures(income: dict) -> list[tuple]:
    """Annual figures as filed. 2025 revenue is the sum of the 2025 source rows."""
    stream, rows = Stream("disclosures"), []
    unaudited = (108, 203, 206, 301, 305, 403, NEW_ENTITY)
    cost_above_revenue = (104, 202, 302, 404)
    for club in CLUB_IDS:
        if club != NEW_ENTITY:
            basis = income[club, 2025] or millions(61)  # 307 filed for 2024 but not for 2025
            revenue = round_to(float(basis) * stream.between(.88, .96), 1000)
            cost = round_to(float(revenue) * stream.between(.86, 1.03), 1000)
            rows.append((club, 2024, revenue, cost, "audited", date(2025, stream.whole(3, 6), stream.whole(1, 28))))
        ratio = stream.between(1.02, 1.08) if club in cost_above_revenue else stream.between(.84, .97)
        revenue, cost = income[club, 2025], money(float(income[club, 2025]) * ratio)
        status, filed = "unaudited" if club in unaudited else "audited", date(2026, stream.whole(3, 6), stream.whole(1, 28))
        if club == 301:
            cost = Decimal("30000000.00")
        elif club == 206:
            cost = None
        elif club == NEW_ENTITY:
            cost = Decimal("845300.00")  # set-up costs before the first match
        elif club == UNDISCLOSED:
            revenue = cost = filed = None
            status = "not_filed"
        rows.append((club, 2025, revenue, cost, status, filed))
    require(len(rows) == 63, "63 disclosures")
    return rows


def make_returns(monthly: dict) -> list[tuple]:
    stream, rows = Stream("returns"), []
    for club in CLUB_IDS:
        for year in (2025, 2026):
            for month in range(1, 13):
                day = min(SETTLEMENT, month_end(year, month) + timedelta(days=stream.whole(4, 18)))
                status = "submitted"
                if (club, year) == (UNDISCLOSED, 2025) or (club, year, month) == (UNDISCLOSED, 2026, 8):
                    status, day = "missing", None
                elif (club, year) == (NEW_ENTITY, 2025) or (club, year, month) == (NO_SPONSOR, 2026, 6):
                    status = "nil"
                require((status == "submitted") == ((club, year, month, "merchandise") in monthly), "return against rows")
                rows.append((club, year * 100 + month, status, day))
    return rows


def check_finance(fin: dict, players: list, fixtures: list) -> None:
    """Every promise about money that the lessons rely on. Adds the measures to fin."""
    income26 = {c: fin["income"][c, 2026] for c in CLUB_IDS}
    streams, cost, book, costs = fin["streams"], fin["operating_cost"], fin["book"], fin["costs"]
    result = {c: income26[c] - cost[c] + (VENUE_HIRE if c == NEUTRAL_HOST else 0) for c in CLUB_IDS}

    # Ties and boundaries
    require(income26[INCOME_TIE[0]] == income26[INCOME_TIE[1]], "income tie")
    require(cost[COST_TIE[0]] == cost[COST_TIE[1]], "cost tie")
    require(len(set(income26.values())) == 31 and len(set(cost.values())) == 31, "unplanned tie")
    require(sorted(cost.values(), reverse=True).index(cost[COST_TIE[0]]) < 14, "the cost tie must be in the top half")
    for club, amount in EXACT_2025_REVENUE.items():
        require(fin["income"][club, 2025] == amount, f"2025 revenue of {club}")

    # Shape of the income
    require(millions(15) <= min(income26.values()) and max(income26.values()) <= millions(221), "income range")
    commercial = {c: streams[c, 2026]["club_sponsorship"] + streams[c, 2026]["merchandise"] for c in CLUB_IDS}
    runner_up = max(v for c, v in commercial.items() if c != COMMERCIAL_LEADER)
    require(commercial[COMMERCIAL_LEADER] >= runner_up * Decimal("1.15"), "commercial leader")
    require(streams[NO_SPONSOR, 2026]["club_sponsorship"] == 0, "408 has no sponsorship")
    require(streams[LOW_SPONSOR, 2026]["club_sponsorship"] == 600_000, "305 sponsorship")
    for club in CLUB_IDS:
        if club not in (COMMERCIAL_LEADER, LOW_SPONSOR, NO_SPONSOR):
            share = {k: round(float(v / income26[club]), 3) for k, v in streams[club, 2026].items()}
            require(.44 <= share["domestic_operations"] <= .61 and .14 <= share["club_sponsorship"] <= .36
                    and .075 <= share["merchandise"] <= .20, f"{club} income mix {share}")

    # Pay and results
    employment = defaultdict(lambda: ZERO)
    for row in fin["player_pay"] + fin["staff_pay"]:
        employment[row["club"]] += row["total"]
    for club in CLUB_IDS:
        ratio = employment[club] / income26[club]
        if club == HIGH_WAGES:
            require(ratio > Decimal("0.80"), "104 wage ratio")
        else:
            require(Decimal("0.45") <= ratio <= Decimal("0.76"), f"{club} wage ratio {ratio:.3f}")
    require(result[DEEP_RUN] < 0 < min(result[EARLY_EXIT], result[WEAK_CASH]), "story results")
    require(len(fin["player_pay"]) == 9564 and len(fin["staff_pay"]) == 5857, "payroll rows")
    require([c["club"] for c in players if c["salary"] == 5_000_000] == [HIGH_WAGES], "one player on the 5m limit")
    at_104 = sorted((c["salary"] for c in players if c["club"] == HIGH_WAGES), reverse=True)
    require(at_104[1] == at_104[2] == 9_500_000 and len(set(at_104)) == len(at_104) - 1, "equal pair at 104")

    # Cash
    overdue = defaultdict(lambda: ZERO)
    for item in book.instalments:
        if item["due"] <= SETTLEMENT:
            overdue[item["owner"]] += item["amount"] - item["received"]
    for club in CLUB_IDS:
        require((fin["closing"][club] < cost[club] / 12) == (club == WEAK_CASH), f"{club} closing cash {fin['closing'][club]}")
    require(overdue[WEAK_CASH] > millions(3), "204 overdue sponsors")
    require(overdue[ORGANISER] == millions("7.5"), "organiser overdue")
    central = book.owned_by(ORGANISER)
    received = total(r["amount"] for r in book.receipts if r["owner"] == ORGANISER and r["day"] >= YEAR_START)
    require(total(recognised(c, 2026) for c in central) == millions(254) and received == millions(243), "organiser income")
    media = [item for c in central if c["category"] == "broadcast_rights" for item in c["dues"]]
    require(total(i["received"] for i in media) == millions(172), "broadcast receipts")
    require(total(i["amount"] for i in media if i["due"] <= SETTLEMENT) == millions(178), "broadcast due")
    elsewhere = fin["staff_total"][ORGANISER] + fin["fees"] + VENUE_HIRE
    paid = total(p["amount"] for p in costs.payments if p["owner"] == ORGANISER) + elsewhere
    require(costs.total(ORGANISER) + elsewhere == ORGANISER_COST_TOTAL, "organiser costs")
    require(ORGANISER_COST_TOTAL - paid == ORGANISER_UNPAID, "organiser unpaid costs")
    headroom = (fin["opening"][ORGANISER] + received + fin["tickets"][ORGANISER] - ORGANISER_COST_TOTAL - BROADCAST_POOL
                - millions(30))
    require(headroom >= PRIZE_POOL, "funding headroom below the pool")

    # Venues
    home = {c: [f for f in fixtures if f["owner"] == c] for c in CLUB_IDS}
    hosting = defaultdict(lambda: ZERO)
    for row in costs.rows:
        if row["fixture"]:
            hosting[row["owner"], row["fixture"]] += row["amount"]
    average = {c: sum(f["attendance"] for f in fs) / len(fs) for c, fs in home.items()}
    occupancy = {c: sum(f["attendance"] / f["usable"] for f in fs) / len(fs) for c, fs in home.items()}
    contribution = {c: total(f["net_receipts"] - hosting[c, f["id"]] for f in fs) / len(fs) for c, fs in home.items()}
    require(max(average, key=average.get) == GATE_LEADER, "103 has the best average crowd")
    require(sorted(occupancy, key=occupancy.get, reverse=True)[:2] == [SMALL_AND_FULL, GATE_LEADER], "occupancy leaders")
    require(contribution[SMALL_AND_FULL] < contribution[GATE_LEADER], "407 against 103")
    fin.update(result=result, employment=employment, overdue=overdue, commercial=commercial, average=average,
               occupancy=occupancy, contribution=contribution, headroom=headroom, organiser_received=received,
               organiser_paid=paid)


# =====================================================================
# 7. Staging and practice rows
# =====================================================================

EXPENSE_FILE, RECEIPT_FILE = "expenses_2026_12.csv", "receipts_2026_12.csv"
STAGED_CATEGORIES = ["administration", "equipment", "marketing", "medical", "stadium_maintenance", "technology"]


def club_code(club: int) -> str:
    return f"P{club // 100}-{club % 100:02d}"


def staged_expenses(stream: Stream, fixtures: list[dict]) -> tuple[list[tuple], tuple]:
    """60 rows: 54 good, 3 repeats, 3 with an unknown club. One good amount was mistyped."""
    def line(number, amount, club=None, category=None, day=None, fixture=None) -> list:
        club, category = club or stream.pick(CLUB_IDS), category or stream.pick(STAGED_CATEGORIES)
        day = day or date(2026, 12, stream.whole(1, 21))
        return [f"SUP-{number}", club_code(club), category, fixture, day, Decimal(amount), f"{LABELS[category]} invoice"]

    repeated = [line(7001, "12500.00"), line(7002, "3275.40"), line(7003, "860.25")]
    good = repeated + [
        line(7004, "1540.00", 302, "equipment", date(2026, 12, 8)),  # the sender's control total has 1,450.00
        line(7005, "4800.00", 207, "medical", date(2026, 12, 4)),    # an honest pair: same club, category and
        line(7006, "4800.00", 207, "medical", date(2026, 12, 11))]   # amount, but two supplier references
    for f in fixtures:
        if f["stage"] == "SF":
            good.append(line(7001 + len(good), money(stream.whole(400_000, 2_400_000) / 100), f["home"], "match_operations",
                             f["day"], f["id"]))
    unknown = [line(7055, "2310.75"), line(7056, "6480.00"), line(7057, "995.60")]
    used = {row[5] for row in good + unknown} | {Decimal("1450.00")}
    while len(good) < 54:
        amount = money(stream.whole(40_000, 2_400_000) / 100)
        if amount not in used:
            used.add(amount)
            good.append(line(7001 + len(good), amount))
    rows = stream.shuffled(good)
    for row, code, place in zip(unknown, ("P5-01", "P2-09", None), (12, 27, 44)):
        row[1] = code
        rows.insert(place, row)
    rows += repeated
    staged = [(n, EXPENSE_FILE, *row) for n, row in enumerate(rows, start=1)]
    require(len(staged) == 60 and len({row[5] for row in good}) == 53, "staged expenses")
    return staged, (EXPENSE_FILE, 57, total(row[7] for row in staged) - Decimal("16725.65"))


def staged_receipts(stream: Stream, book: ContractBook) -> tuple[list[tuple], tuple]:
    """40 rows: 36 good, 2 without a contract reference, 2 with one that does not exist."""
    names = {p[0]: p[1] for p in CENTRAL_PARTNERS + SPONSORS}
    current = [c for c in book.contracts if c["start"] <= SETTLEMENT <= c["end"]]
    rows = []
    for n in range(1, 41):
        contract = stream.pick(current)
        reference = {9: None, 23: None, 17: "VL-C-9999", 34: "VL-C-0000"}.get(n, contract["ref"])
        note = None if reference else "Payment on account; sponsor will send the contract reference"
        rows.append((n, RECEIPT_FILE, f"IMP-{8000 + n}", reference, names[contract["partner"]],
                     date(2026, 12, stream.whole(1, 24)), money(stream.whole(500_000, 9_000_000) / 100), note))
    return rows, (RECEIPT_FILE, 40, total(row[6] for row in rows))


PRACTICE_APPROVED = date(2026, 12, 21)
PRACTICE_OBLIGATIONS = [  # obligation, club, amount, approved on
    (1, 101, Decimal("2000000.00"), PRACTICE_APPROVED), (2, 105, Decimal("1800000.00"), PRACTICE_APPROVED),
    (3, 202, Decimal("3000000.00"), PRACTICE_APPROVED), (4, 206, Decimal("1700000.00"), None),
    (5, 303, Decimal("1500000.00"), PRACTICE_APPROVED), (6, 404, Decimal("1600000.00"), PRACTICE_APPROVED)]
PRACTICE_PAYMENTS = [  # reference, obligation, instalment, paid on, amount
    ("PRACTICE-101-01", 1, 1, date(2026, 12, 22), Decimal("2000000.00")),
    ("PRACTICE-105-01", 2, 1, date(2026, 12, 22), Decimal("900000.00")),
    ("PRACTICE-105-02", 2, 2, date(2026, 12, 28), Decimal("900000.00")),
    ("PRACTICE-202-01", 3, 1, date(2026, 12, 22), Decimal("1000000.00")),
    ("PRACTICE-202-02", 3, 2, date(2026, 12, 28), Decimal("750000.50")),
    ("PRACTICE-404-01", 6, 1, date(2026, 12, 23), Decimal("600000.00")),
    ("PRACTICE-404-02", 6, 2, date(2026, 12, 29), Decimal("1000000.00"))]


# =====================================================================
# 8. Tables and control totals
# =====================================================================

class Table:
    """One insert target: name, column names in a string, rows, and a comment for the SQL file."""

    def __init__(self, name: str, columns: str, rows: list, note: str):
        self.name, self.columns, self.rows, self.note = name, columns.split(), rows, note
        require(all(len(row) == len(self.columns) for row in rows), f"{name}: row width")

    def column(self, name: str) -> list:
        return [row[self.columns.index(name)] for row in self.rows]


APPROVER = "Finance Committee Chair"


def reference_tables() -> list[Table]:
    periods = []
    for index in range(27):
        year, month = 2025 + index // 12, index % 12 + 1
        periods.append((year * 100 + month, year, date(year, month, 1), month_end(year, month), close_date(year, month),
                        "future" if year == 2027 else "closed"))
    stream, stadiums, clubs = Stream("stadium assumptions"), [], []
    for club, c in CLUBS.items():
        country, short = COUNTRY_ID[c["country"]], c["name"].removesuffix(" FC")
        stadiums.append((club, c["stadium"], c["city"], country, c["capacity"], c["opened"],
                         round_to(50_000 + c["capacity"] * stream.between(5.0, 6.0), 100),
                         round_to(stream.between(2900, 3500), 50),
                         round_to(c["capacity"] * stream.between(28, 45), 1000)))
        clubs.append((club, club_code(club), c["name"], short, country, c["city"], c["founded"], club,
                      f"office@{plain(short).replace(' ', '-')}.example"))
    return [
        Table("country", "country_id country_code country_name association_name",
              [(COUNTRY_ID[k], k, v[0], f"Victors League Member Association, {v[0]}") for k, v in COUNTRIES.items()],
              "Countries are real. The association names are invented."),
        Table("season", "season_id season_code start_date end_date settlement_date",
              [(SEASON_ID, "2026", MATCHDAY_TUESDAY[1], FINAL_DATE, SETTLEMENT)], "The first Victors League season."),
        Table("reporting_period", "period_id financial_year period_start period_end close_date period_status", periods,
              "24 closed months and 3 future ones. December 2026 closed early."),
        Table("named_date", "date_code as_of_date description", [
            ("PRE_TRANSFER", date(2026, 8, 31), "Squads the day before the 1 September transfers"),
            ("OPENING_NIGHT", date(2026, 9, 1), "Groups A to D have played once, groups E to H have not"),
            ("AFTER_MD3", date(2026, 9, 30), "Halfway through the group stage"),
            ("GROUP_END", date(2026, 10, 28), "Final group tables"),
            ("NOV_CLOSE", date(2026, 11, 30), "Sponsor report date and forecast cut-off"),
            ("SETTLEMENT", SETTLEMENT, "Year close, cash cut-off and prize settlement")],
              "Lessons use these, never the computer clock."),
        Table("entity", "entity_id entity_type entity_name", [(ORGANISER, "organiser", "Victors League Organisation")]
              + [(club, "club", c["name"]) for club, c in CLUBS.items()], "The organiser and 32 clubs."),
        Table("stadium", "stadium_id stadium_name city country_id nominal_capacity opened_year match_operating_cost "
              "security_cost_per_1000 annual_maintenance_cost", stadiums, "stadium_id is the home club's number."),
        Table("club", "club_id club_code club_name short_name country_id city founded_year home_stadium_id contact_email",
              clubs, "club_id = pot x 100 + slot."),
        Table("business_partner", "partner_id partner_name partner_type",
              CENTRAL_PARTNERS + SPONSORS + [(i, name, "supplier") for name, i in SUPPLIER_ID.items()], "Invented companies."),
        Table("finance_category", "category_code category_name direction category_group is_commercial is_comparable source_table",
              FINANCE_CATEGORIES, "Each category has one permitted source table."),
        Table("stage", "stage_code stage_name stage_order legs",
              [("GROUP", "Group stage", 1, 2), ("R16", "Round of 16", 2, 2), ("QF", "Quarter-final", 3, 2),
               ("SF", "Semi-final", 4, 2), ("FINAL", "Final", 5, 1)], "Competition stages."),
        Table("ticket_category", "ticket_category_code ticket_category_name display_order", TICKET_CATEGORIES, "Ticket types."),
        Table("player_position", "position_code position_name position_line display_order",
              [(p[0], p[1], p[2], n) for n, p in enumerate(POSITIONS, start=1)], "SW has no current player, on purpose."),
        Table("staff_role", "role_code role_name department", STAFF_ROLES, "Agreed role codes."),
    ]


def expense_tables(costs: Expenses, first: int, last: int, note: str) -> list[Table]:
    """The expense rows numbered first to last, and their payments."""
    return [
        Table("expense", "expense_id expense_ref owner_id category_code partner_id fixture_id expense_date amount description",
              [(r["id"], f"EXP-{r['id']:05d}", r["owner"], r["category"], r["partner"], r["fixture"], r["day"], r["amount"],
                r["description"]) for r in costs.rows if first <= r["id"] <= last], note),
        Table("expense_payment", "expense_payment_id payment_ref expense_id paid_on amount",
              [(p["id"], f"PAY-{p['id']:05d}", p["expense"], p["day"], p["amount"]) for p in costs.payments
               if first <= p["expense"] <= last], "Payments of those costs. No row means unpaid.")]


def seed_tables(players, player_contracts, staff, staff_contracts, fin) -> list[Table]:
    """File 05."""
    book = fin["book"]
    return reference_tables() + [
        Table("player", "player_id player_name country_id date_of_birth position_code",
              [(p["id"], p["name"], COUNTRY_ID[p["country"]], p["born"], p["position"]) for p in players],
              "800 at the start of the year and 16 summer signings."),
        Table("player_contract", "player_contract_id player_id club_id start_date end_date annual_base_salary contract_type "
              "bonus_eligible win_bonus",
              [(c["id"], c["player"], c["club"], c["start"], c["end"], c["salary"], "loan_in" if c["loan"] else "permanent",
                c["eligible"], c["bonus"]) for c in player_contracts], "One spell each, and a second for the eight who moved."),
        Table("staff_member", "staff_id staff_name", staff, "Clubs and organiser."),
        Table("staff_contract", "staff_contract_id staff_id employer_id role_code job_title start_date end_date annual_base_salary",
              [(c["id"], c["staff"], c["employer"], c["role"], c["title"], c["start"], c["end"], c["salary"]) for c in staff_contracts],
              "14 posts at each club, 40 at the organiser, and one replacement manager."),
        Table("commercial_contract", "contract_id contract_ref owner_id partner_id category_code framework_ref signed_on "
              "start_date end_date total_value",
              [(c["id"], c["ref"], c["owner"], c["partner"], c["category"], c["framework"], c["signed"], c["start"], c["end"],
                c["value"]) for c in book.contracts], "15 organiser contracts, then the clubs."),
        Table("contract_instalment", "instalment_id contract_id instalment_no invoice_ref issued_on due_date amount",
              [(i["id"], i["contract"], i["number"], i["ref"], i["issued"], i["due"], i["amount"]) for i in book.instalments],
              "Payment schedules."),
        Table("receipt", "receipt_id receipt_ref receiver_id partner_id instalment_id received_on amount receipt_note",
              [(r["id"], r["ref"], r["owner"], r["partner"], r["instalment"], r["day"], r["amount"], r["note"]) for r in book.receipts],
              "Cash banked up to 28 December 2026."),
        Table("club_monthly_income", "club_id period_id category_code amount",
              [(k[0], k[1] * 100 + k[2], k[3], v) for k, v in sorted(fin["monthly"].items())], "Income with no contract behind it."),
        Table("club_return", "club_id period_id return_status submitted_on", make_returns(fin["monthly"]),
              "Separates a zero month from an unknown one."),
        Table("club_annual_disclosure", "club_id financial_year disclosed_revenue disclosed_operating_expenses audit_status filed_on",
              make_disclosures(fin["income"]), "Annual figures as filed."),
        *expense_tables(fin["costs"], 1, fin["first_match_row"] - 1, "Costs with no match: club overheads, then the organiser."),
        Table("opening_cash", "entity_id as_of_date amount", [(e, YEAR_START, a) for e, a in sorted(fin["opening"].items())],
              "Cash at the start of 1 January 2026."),
        Table("central_budget_line", "season_id category_code amount approved_on scope_note",
              [(SEASON_ID, c, millions(a), date(2026, 1, 15), n) for c, a, n in BUDGET_LINES], "260m income, 120m operating cost."),
        Table("funding_assumption", "season_id assumption_code amount description", [
            (SEASON_ID, "liquidity_reserve", millions(30), "Cash kept back whatever the prize pool"),
            (SEASON_ID, "broadcast_distribution", BROADCAST_POOL, "Shared between the 32 clubs in December"),
            (SEASON_ID, "pool_ceiling", millions(110), "Most the forecast could support; the approved pool is lower")],
              "Inputs to funding headroom."),
        Table("broadcast_policy", "season_id pool_amount equal_share_pct merit_share_pct approved_on recognised_on payment_date",
              [(SEASON_ID, BROADCAST_POOL, Decimal("60.00"), Decimal("40.00"), date(2026, 6, 30), date(2026, 11, 30),
                date(2026, 12, 11))], "How the 40m is shared."),
        Table("transfer_type", "transfer_type movement_class income_category_code expense_category_code", [
            ("broadcast_distribution", "distribution", "broadcast_distribution_received", "broadcast_distribution_paid"),
            ("prize_award", "distribution", "prize_award_received", "prize_award_paid"),
            ("venue_hire", "operating_transfer", "venue_hire_received", "venue_hire_paid")],
              "The transfers themselves are posted by file 08."),
        Table("prize_ruleset", "ruleset_id ruleset_ref season_id version_no status approved_on approved_by",
              [(1, "VL2026-RULES-V1", SEASON_ID, 1, "approved", date(2026, 7, 31), APPROVER)], "One approved version."),
        Table("prize_rule", "ruleset_id trigger_event award_group description award_basis exclusive_group amount",
              [(1, *r[:5], money(r[5])) for r in PRIZE_RULES], "What each result is worth."),
        Table("prize_pool", "pool_id season_id approved_amount pool_status approved_on approved_by",
              [(1, SEASON_ID, PRIZE_POOL, "approved", date(2026, 12, 21), APPROVER)], "A limit, not a payment."),
    ]


def fixture_tables(season, officials, fin) -> list[Table]:
    """File 06."""
    fixtures = season["fixtures"]
    entry = {club: (g, lot) for g, e in season["draw"].items() for club, lot in e["lots"].items()}
    domestic = Stream("domestic positions")

    def timestamp(day: date, clock: str) -> str:
        """London time with its offset written out. Clocks go back on 25 October 2026."""
        return f"{day.isoformat()} {clock}{'+01' if day < date(2026, 10, 25) else '+00'}"

    adjustments = []
    for n, (club, amount, reason, evidence, status) in enumerate(ADJUSTMENTS, start=1):
        signed_off = (date(2026, 12, 21), APPROVER) if status == "approved" else (None, None)
        adjustments.append((n, f"ADJ-2026-{n:03d}", SEASON_ID, club, amount, reason, evidence, status, date(2026, 12, 14), *signed_off))
    return [
        Table("competition_group", "season_id group_code", [(SEASON_ID, g) for g in GROUPS], "Eight groups of four."),
        Table("season_entry", "entry_id season_id club_id group_code pot seed_rank draw_order domestic_position entry_status",
              [(n, SEASON_ID, c, entry[c][0], c // 100, n, entry[c][1], domestic.whole(1, 4), "eligible")
               for n, c in enumerate(CLUB_IDS, start=1)], "The draw. draw_order is the lot: fixture pattern and last tie-breaker."),
        Table("prize_adjustment", "adjustment_id adjustment_ref season_id club_id amount reason evidence_ref status raised_on "
              "authorised_on authorised_by", adjustments, "Here, not in file 05, because each row must point at a season entry."),
        Table("knockout_tie", "tie_id season_id stage_code slot_no side_1_source side_2_source side_1_club_id side_2_club_id "
              "sides_confirmed_on",
              [(t["id"], SEASON_ID, t["stage"], t["slot"], *t["sources"], t["one"], t["two"], t["known"]) for t in season["ties"]],
              "Bracket rule and club, stored as facts. An install check proves them from results."),
        Table("fixture", "fixture_id season_id stage_code group_code matchday tie_id leg_no home_club_id away_club_id stadium_id "
              "is_neutral match_date kickoff_at usable_capacity ticket_owner_id fixture_status completed_at",
              [(f["id"], SEASON_ID, f["stage"], f["group"], f["matchday"], f["tie"], f["leg"], f["home"], f["away"], f["stadium"],
                f["stage"] == "FINAL", f["day"], timestamp(f["day"], "20:00:00"), f["usable"], f["owner"], "completed",
                timestamp(f["day"], "22:30:00" if f["shootout"] else "22:00:00")) for f in fixtures], "The whole season."),
        Table("fixture_result", "fixture_id home_goals away_goals home_shootout away_shootout",
              [(f["id"], f["hg"], f["ag"], *(f["shootout"] or (None, None))) for f in fixtures], "Shootout goals are never match goals."),
        Table("attendance", "fixture_id turnstile_attendance no_shows verified_on",
              [(f["id"], f["attendance"], f["no_shows"], f["day"] + timedelta(days=1)) for f in fixtures], "One count per match."),
        Table("ticket_sale", "fixture_id ticket_category_code tickets_available tickets_sold tickets_refunded "
              "tickets_complimentary unit_price",
              [(f["id"], r["category"], r["available"], r["sold"], r["refunded"], r["free"], r["price"])
               for f in fixtures for r in f["tickets"]], "Four rows per match."),
        Table("official", "official_id official_name country_id", [(o[0], o[1], COUNTRY_ID[o[2]]) for o in officials], "Match officials."),
        Table("fixture_official", "fixture_id official_role official_id fee_amount paid_on",
              [(f["id"], *o) for f in fixtures for o in f["officials"]], "Five per match, never from a playing club's country."),
        *expense_tables(fin["costs"], fin["first_match_row"], len(fin["costs"].rows), "Hosting, away travel and the final."),
    ]


def staging_tables(season, fin) -> list[Table]:
    """File 09, without the control totals."""
    stream = Stream("staging")
    expenses, expense_control = staged_expenses(stream, season["fixtures"])
    receipts, receipt_control = staged_receipts(stream, fin["book"])
    return [
        Table("vl_staging.import_control", "import_file expected_rows expected_amount", [expense_control, receipt_control],
              "What the sender said to expect."),
        Table("vl_staging.expense_import", "import_row_id import_file supplier_ref club_code category_code fixture_id expense_date "
              "amount description", expenses, "Holds repeats, unknown clubs and one mistyped amount, on purpose."),
        Table("vl_staging.receipt_import", "import_row_id import_file receipt_ref contract_ref payer_name received_on amount receipt_note",
              receipts, "Holds missing and invalid contract references, on purpose."),
        Table("vl_practice.obligation", "obligation_id club_id net_amount approved_on", PRACTICE_OBLIGATIONS,
              "Invented round amounts, unrelated to the real awards."),
        Table("vl_practice.payment", "payment_ref obligation_id instalment_no paid_on amount", PRACTICE_PAYMENTS,
              "One payment is dated after the cut-off."),
    ]


def gross_awards(season: dict) -> dict[int, Decimal]:
    """Award per club before adjustments, straight from the prize rules."""
    awards = {c: PRIZE["entry"] for c in CLUB_IDS}
    for f in season["fixtures"]:
        if f["stage"] == "GROUP" and f["hg"] == f["ag"]:
            awards[f["home"]] += PRIZE["group_draw"]
            awards[f["away"]] += PRIZE["group_draw"]
        elif f["stage"] == "GROUP":
            awards[f["home"] if f["hg"] > f["ag"] else f["away"]] += PRIZE["group_win"]
    for t in season["ties"]:
        if t["stage"] == "FINAL":
            awards[t["winner"]] += PRIZE["champion"]
            awards[t["loser"]] += PRIZE["runner_up"]
            continue
        for club in (t["one"], t["two"]):
            awards[club] += PRIZE[f"{t['stage'].lower()}_appearance"]
            if t["stage"] == "R16":
                awards[club] += PRIZE["group_qualified"]
    return {c: money(a) for c, a in awards.items()}


MONEY_COLUMNS = {
    "stadium": "match_operating_cost security_cost_per_1000 annual_maintenance_cost",
    "fixture_official": "fee_amount",
    "player_contract": "annual_base_salary win_bonus",
    "staff_contract": "annual_base_salary",
    "commercial_contract": "total_value",
    "contract_instalment": "amount",
    "receipt": "amount",
    "club_monthly_income": "amount",
    "club_annual_disclosure": "disclosed_revenue disclosed_operating_expenses",
    "expense": "amount",
    "expense_payment": "amount",
    "opening_cash": "amount",
    "central_budget_line": "amount",
    "funding_assumption": "amount",
    "broadcast_policy": "pool_amount",
    "prize_rule": "amount",
    "prize_pool": "approved_amount",
    "prize_adjustment": "amount",
    "vl_staging.import_control": "expected_amount",
    "vl_staging.expense_import": "amount",
    "vl_staging.receipt_import": "amount",
    "vl_practice.obligation": "net_amount",
    "vl_practice.payment": "amount",
}
SETTLEMENT_TABLES = ["settlement_batch", "settlement_obligation", "settlement_obligation_component", "settlement_payment",
                     "settlement_event"]


def group_line(row: dict) -> str:
    return (f"{row['place']}:{row['club']} W{row['won']} D{row['drawn']} L{row['lost']} "
            f"F{row['gf']} A{row['ga']} P{row['points']}{' lot' if row['by_lot'] else ''}")


def control_totals(season, fin, tables) -> dict[str, object]:
    """What the database should say, by check name. Whole numbers, Decimal money and text."""
    fixtures, ties, expected = season["fixtures"], season["ties"], {}

    # Rows and money per table. Files 05, 06 and 09 load most tables twice at most.
    counts, sums = defaultdict(int), defaultdict(lambda: ZERO)
    for table in tables:
        counts[table.name] += len(table.rows)
        for column in MONEY_COLUMNS.get(table.name, "").split():
            sums[f"{table.name}.{column}"] += total(v for v in table.column(column) if v is not None)
    for kind in ("player", "staff"):  # posted by file 08
        counts[f"{kind}_payroll"] = len(fin[f"{kind}_pay"])
        for column, key in (("base_pay", "base"), ("bonus_pay", "bonus"), ("one_off_pay", "one_off"), ("employer_cost", "employer")):
            sums[f"{kind}_payroll.{column}"] = total(r[key] for r in fin[f"{kind}_pay"])
    counts["internal_transfer"], sums["internal_transfer.amount"] = 33, BROADCAST_POOL + VENUE_HIRE
    counts.update(dict.fromkeys(SETTLEMENT_TABLES, 0))
    expected.update({f"rows {name}": counts[name] for name in sorted(counts)})
    expected.update({f"sum {name}": sums[name] for name in sorted(sums)})

    # Sport
    group = [f for f in fixtures if f["stage"] == "GROUP"]
    expected.update({f"fixtures {stage}": sum(f["stage"] == stage for f in fixtures) for stage in STAGES})
    expected.update({
        "group draws": season["draws"],
        "group points": 288 - season["draws"],
        "goals, all matches": sum(f["hg"] + f["ag"] for f in fixtures),
        "goals, group stage": sum(f["hg"] + f["ag"] for f in group),
        "attendance, all matches": sum(f["attendance"] for f in fixtures),
        "attendance, group stage": sum(f["attendance"] for f in group),
        "tickets sold": sum(r["sold"] for f in fixtures for r in f["tickets"])})
    expected.update({f"group {g} table": "; ".join(group_line(row) for row in season["tables"][g]) for g in GROUPS})
    expected["qualifiers"] = ", ".join(str(c) for c in sorted(row["club"] for g in GROUPS for row in season["tables"][g][:2]))
    for t in ties:
        shootout = f" (shootout {t['shootout'][0]}-{t['shootout'][1]})" if t["shootout"] else ""
        expected[f"tie {t['id']}"] = f"{t['one']} {t['goals'][0]}-{t['goals'][1]} {t['two']}{shootout}, winner {t['winner']}"
    expected["champion"], expected["runner-up"] = str(ties[-1]["winner"]), str(ties[-1]["loser"])

    # Awards
    awards = gross_awards(season)
    gross, adjustments = total(awards.values()), total(a[1] for a in ADJUSTMENTS if a[4] == "approved")
    group_results = PRIZE["group_win"] * (96 - season["draws"]) + PRIZE["group_draw"] * 2 * season["draws"]
    require(gross == millions("95.1") - 100_000 * season["draws"], "gross awards")
    require(gross - group_results == millions("75.9") and adjustments == Decimal("-112345.67"), "award components")
    expected.update({
        "gross awards": gross, "awards other than group results": gross - group_results, "approved adjustments": adjustments,
        "net entitlement": gross + adjustments, "unallocated pool": PRIZE_POOL - gross - adjustments})

    # Organiser: the inputs to funding headroom
    expected.update({
        "gross ticket receipts": total(r["sold"] * r["price"] for f in fixtures for r in f["tickets"]),
        "net ticket receipts": total(f["net_receipts"] for f in fixtures),
        "net ticket receipts, final": fin["tickets"][ORGANISER],
        "organiser opening cash": fin["opening"][ORGANISER],
        "organiser contract income 2026": millions(254),
        "organiser contract receipts 2026": fin["organiser_received"],
        "organiser overdue": fin["overdue"][ORGANISER],
        "organiser not yet due, 2026 contracts": millions("3.5"),
        "organiser operating cost recognised": ORGANISER_COST_TOTAL,
        "organiser operating cost paid": fin["organiser_paid"],
        "organiser distributions paid": BROADCAST_POOL,
        "organiser funding headroom": fin["headroom"]})

    # Clubs
    for club in CLUB_IDS:
        expected[f"external income {club}"] = fin["income"][club, 2026]
        expected[f"operating cost {club}"] = fin["operating_cost"][club]
        expected[f"player payroll {club}"] = total(r["total"] for r in fin["player_pay"] if r["club"] == club)
        expected[f"broadcast share {club}"] = fin["shares"][club]
        expected[f"gross award {club}"] = awards[club]
    expected.update({f"staff payroll {owner}": amount for owner, amount in fin["staff_total"].items()})
    return expected


def stored_totals(expected: dict[str, object]) -> list[tuple[str, Decimal]]:
    """The subset kept in vl.control_total, under the names that v_control_total recomputes."""
    single = {
        "goals_total": "goals, all matches", "group_draws": "group draws", "attendance_total": "attendance, all matches",
        "tickets_sold_total": "tickets sold", "ticket_net_receipts_total": "net ticket receipts",
        "final_net_receipts": "net ticket receipts, final", "official_fees_total": "sum fixture_official.fee_amount",
        "expense_total": "sum expense.amount", "expense_paid_total": "sum expense_payment.amount",
        "contract_value_total": "sum commercial_contract.total_value", "receipt_total": "sum receipt.amount",
        "club_monthly_income_total": "sum club_monthly_income.amount", "gross_awards_total": "gross awards",
        "net_entitlement_total": "net entitlement", "champion_club_id": "champion", "runner_up_club_id": "runner-up"}
    rows = [(name, money(expected[source])) for name, source in single.items()]
    for kind in ("player", "staff"):
        rows.append((f"{kind}_payroll_total", total(v for k, v in expected.items() if k.startswith(f"{kind} payroll "))))
    for stored, checked in (("player_payroll_", "player payroll "), ("staff_payroll_", "staff payroll "),
                            ("broadcast_share_", "broadcast share "), ("external_income_", "external income "),
                            ("operating_costs_", "operating cost ")):
        rows += [(stored + k.removeprefix(checked), v) for k, v in expected.items() if k.startswith(checked)]
    return rows


# =====================================================================
# 9. SQL writer and main()
# =====================================================================

def literal(value) -> str:
    if value is None:
        return "null"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, Decimal):
        require(value == value.quantize(PENNY), f"more than two decimal places: {value}")
        return f"{value:.2f}"
    if isinstance(value, date):
        return f"'{value.isoformat()}'"
    return "'" + str(value).replace("'", "''") + "'"


def value_rows(rows) -> str:
    return ",\n".join("(" + ", ".join(literal(v) for v in row) + ")" for row in rows) + ";"


def header(title: str, lines: list[str]) -> list[str]:
    rule = "-- " + "=" * 69
    return [rule, "-- Victors League - The Business of Football", f"-- {title}", "--", *[f"-- {line}".rstrip() for line in lines],
            "--", f"-- Generated by tools/generate_seed.py. Seed {SEED}, version {SEED_VERSION}.",
            "-- Change the generator, not this file.", rule, ""]


def sql_file(title: str, notes: list[str], tables: list[Table], search_path: str | None = None) -> str:
    lines = header(title, notes) + ["begin;", ""]
    if search_path:
        lines += [f"set local search_path = {search_path};", ""]
    for table in tables:
        lines.append(f"-- {table.name}: {len(table.rows)} row{'' if len(table.rows) == 1 else 's'}. {table.note}")
        for start in range(0, len(table.rows), ROWS_PER_INSERT):
            lines.append(f"insert into {table.name} ({', '.join(table.columns)}) values")
            lines.append(value_rows(table.rows[start:start + ROWS_PER_INSERT]))
        lines.append("")
    return "\n".join(lines + ["commit;", ""])


CONTROL_QUERIES = """
-- ---------------------------------------------------------------------
-- 3. Working tables, built from base tables only. No vl view is used.
-- ---------------------------------------------------------------------

-- Two rows per match, one from each club's side.
create temporary table ctl_side on commit drop as
select f.fixture_id, f.stage_code, f.group_code, f.tie_id, f.home_club_id as club_id,
       r.home_goals as goals_for, r.away_goals as goals_against,
       r.home_shootout as shootout_for, r.away_shootout as shootout_against
from fixture f
join fixture_result r on r.fixture_id = f.fixture_id
union all
select f.fixture_id, f.stage_code, f.group_code, f.tie_id, f.away_club_id,
       r.away_goals, r.home_goals, r.away_shootout, r.home_shootout
from fixture f
join fixture_result r on r.fixture_id = f.fixture_id;

create temporary table ctl_group on commit drop as
with tally as (
    select s.group_code, s.club_id, e.draw_order,
           count(*) filter (where s.goals_for > s.goals_against) as won,
           count(*) filter (where s.goals_for = s.goals_against) as drawn,
           count(*) filter (where s.goals_for < s.goals_against) as lost,
           sum(s.goals_for) as gf,
           sum(s.goals_against) as ga
    from ctl_side s
    join season_entry e on e.club_id = s.club_id
    where s.stage_code = 'GROUP'
    group by s.group_code, s.club_id, e.draw_order
)
select tally.*,
       won * 3 + drawn as points,
       row_number() over (partition by group_code
                          order by won * 3 + drawn desc, gf - ga desc, gf desc, draw_order) as place,
       count(*) over (partition by group_code, won * 3 + drawn, gf - ga, gf) > 1 as by_lot
from tally;

create temporary table ctl_tie on commit drop as
with score as (
    select t.tie_id, t.stage_code, t.side_1_club_id as side_1, t.side_2_club_id as side_2,
           sum(s.goals_for) as goals_1, sum(s.goals_against) as goals_2,
           max(s.shootout_for) as shootout_1, max(s.shootout_against) as shootout_2
    from knockout_tie t
    join ctl_side s on s.tie_id = t.tie_id and s.club_id = t.side_1_club_id
    group by t.tie_id, t.stage_code, t.side_1_club_id, t.side_2_club_id
)
select score.*,
       case when goals_1 > goals_2 then side_1
            when goals_2 > goals_1 then side_2
            when shootout_1 > shootout_2 then side_1
            when shootout_2 > shootout_1 then side_2
       end as winner
from score;

-- Contract income for 2026. The first k months of an n-month contract earn
-- round(value * k / n, 2), so a year is the difference between two such amounts.
create temporary table ctl_contract on commit drop as
with term as (
    select c.contract_id, c.owner_id, c.total_value,
           extract(year from c.start_date) * 12 + extract(month from c.start_date) as first_month,
           (extract(year from c.end_date) - extract(year from c.start_date)) * 12
           + extract(month from c.end_date) - extract(month from c.start_date) + 1 as months
    from commercial_contract c
)
select contract_id, owner_id,
       round(total_value * least(months, greatest(0, 2027 * 12 + 1 - first_month)) / months, 2)
       - round(total_value * least(months, greatest(0, 2026 * 12 + 1 - first_month)) / months, 2) as income_2026
from term;

create temporary table ctl_payroll on commit drop as
select 'player'::text as kind, c.club_id as owner_id,
       sum(p.base_pay + p.bonus_pay + p.one_off_pay + p.employer_cost) as amount
from player_payroll p
join player_contract c on c.player_contract_id = p.player_contract_id
group by c.club_id
union all
select 'staff', c.employer_id, sum(p.base_pay + p.bonus_pay + p.one_off_pay + p.employer_cost)
from staff_payroll p
join staff_contract c on c.staff_contract_id = p.staff_contract_id
group by c.employer_id;

create temporary table ctl_award on commit drop as
with earned as (
    select e.club_id, 'entry'::text as trigger_event
    from season_entry e where e.entry_status = 'eligible'
    union all
    select club_id, case when goals_for > goals_against then 'group_win' else 'group_draw' end
    from ctl_side where stage_code = 'GROUP' and goals_for >= goals_against
    union all
    select club_id, 'group_qualified' from ctl_group where place <= 2
    union all
    select distinct club_id, lower(stage_code) || '_appearance'
    from ctl_side where stage_code in ('R16', 'QF', 'SF')
    union all
    select winner, 'champion' from ctl_tie where stage_code = 'FINAL'
    union all
    select case when winner = side_1 then side_2 else side_1 end, 'runner_up'
    from ctl_tie where stage_code = 'FINAL'
)
select e.club_id, r.award_group, sum(r.amount) as amount
from earned e
join prize_rule r on r.trigger_event = e.trigger_event
join prize_ruleset v on v.ruleset_id = r.ruleset_id and v.status = 'approved'
group by e.club_id, r.award_group;

-- ---------------------------------------------------------------------
-- 4. The same figures, queried
-- ---------------------------------------------------------------------

{table_queries}

insert into ctl_actual (check_name, number_value)
select 'fixtures ' || stage_code, count(*) from fixture group by stage_code
union all
select 'group draws', count(*)
from fixture f join fixture_result r on r.fixture_id = f.fixture_id
where f.stage_code = 'GROUP' and r.home_goals = r.away_goals
union all
select 'group points', sum(points) from ctl_group
union all
select 'goals, all matches', sum(goals_for) from ctl_side
union all
select 'goals, group stage', sum(goals_for) from ctl_side where stage_code = 'GROUP'
union all
select 'attendance, all matches', sum(turnstile_attendance) from attendance
union all
select 'attendance, group stage', sum(a.turnstile_attendance)
from attendance a join fixture f on f.fixture_id = a.fixture_id
where f.stage_code = 'GROUP'
union all
select 'tickets sold', sum(tickets_sold) from ticket_sale
union all
select 'gross ticket receipts', sum(tickets_sold * unit_price) from ticket_sale
union all
select 'net ticket receipts', sum((tickets_sold - tickets_refunded) * unit_price) from ticket_sale
union all
select 'net ticket receipts, final', sum((t.tickets_sold - t.tickets_refunded) * t.unit_price)
from ticket_sale t join fixture f on f.fixture_id = t.fixture_id
where f.stage_code = 'FINAL';

insert into ctl_actual (check_name, number_value)
select 'gross award ' || club_id, sum(amount) from ctl_award group by club_id
union all
select 'gross awards', sum(amount) from ctl_award
union all
select 'awards other than group results', sum(amount) from ctl_award where award_group <> 'group_result'
union all
select 'approved adjustments', sum(amount) from prize_adjustment where status = 'approved'
union all
select 'net entitlement',
       (select sum(amount) from ctl_award)
       + (select sum(amount) from prize_adjustment where status = 'approved')
union all
select 'unallocated pool',
       (select approved_amount from prize_pool)
       - (select sum(amount) from ctl_award)
       - (select sum(amount) from prize_adjustment where status = 'approved');

-- Clubs: income from outside, operating cost, payroll and the broadcast share.
insert into ctl_actual (check_name, number_value)
select 'external income ' || c.club_id,
       (select coalesce(sum(x.income_2026), 0) from ctl_contract x where x.owner_id = c.club_id)
       + (select coalesce(sum(m.amount), 0) from club_monthly_income m
          where m.club_id = c.club_id and m.period_id between 202601 and 202612)
       + (select coalesce(sum((t.tickets_sold - t.tickets_refunded) * t.unit_price), 0)
          from ticket_sale t join fixture f on f.fixture_id = t.fixture_id
          where f.ticket_owner_id = c.club_id)
from club c
union all
select 'operating cost ' || c.club_id,
       (select sum(e.amount) from expense e where e.owner_id = c.club_id)
       + (select sum(p.amount) from ctl_payroll p where p.owner_id = c.club_id)
from club c
union all
select kind || ' payroll ' || owner_id, amount from ctl_payroll
union all
select 'broadcast share ' || receiver_id, sum(amount)
from internal_transfer
where transfer_type = 'broadcast_distribution'
group by receiver_id;

-- Organiser: the inputs to funding headroom at 28 December 2026.
insert into ctl_actual (check_name, number_value)
select 'organiser opening cash', amount from opening_cash where entity_id = 1
union all
select 'organiser contract income 2026', sum(income_2026) from ctl_contract where owner_id = 1
union all
select 'organiser contract receipts 2026', sum(amount) from receipt
where receiver_id = 1 and received_on between '2026-01-01' and '2026-12-28'
union all
select 'organiser overdue',
       (select sum(i.amount)
        from contract_instalment i join commercial_contract c on c.contract_id = i.contract_id
        where c.owner_id = 1 and i.due_date <= '2026-12-28')
       - (select sum(amount) from receipt where receiver_id = 1 and received_on <= '2026-12-28')
union all
select 'organiser not yet due, 2026 contracts', sum(i.amount)
from contract_instalment i join commercial_contract c on c.contract_id = i.contract_id
where c.owner_id = 1 and c.end_date = '2026-12-31' and i.due_date > '2026-12-28'
union all
select 'organiser operating cost recognised',
       (select sum(amount) from expense where owner_id = 1)
       + (select sum(amount) from ctl_payroll where owner_id = 1)
       + (select sum(fee_amount) from fixture_official)
       + (select sum(amount) from internal_transfer where payer_id = 1 and transfer_type = 'venue_hire')
union all
select 'organiser operating cost paid',
       (select sum(p.amount)
        from expense_payment p join expense e on e.expense_id = p.expense_id
        where e.owner_id = 1 and p.paid_on <= '2026-12-28')
       + (select sum(p.base_pay + p.bonus_pay + p.one_off_pay + p.employer_cost)
          from staff_payroll p join staff_contract c on c.staff_contract_id = p.staff_contract_id
          where c.employer_id = 1 and p.paid_on <= '2026-12-28')
       + (select sum(fee_amount) from fixture_official where paid_on <= '2026-12-28')
       + (select sum(amount) from internal_transfer
          where payer_id = 1 and transfer_type = 'venue_hire' and paid_on <= '2026-12-28')
union all
select 'organiser distributions paid', sum(amount)
from internal_transfer
where payer_id = 1 and transfer_type = 'broadcast_distribution' and paid_on <= '2026-12-28';

-- Headroom = opening cash + receipts + final tickets
--            - operating costs, paid or not - distributions - reserve.
insert into ctl_actual (check_name, number_value)
select 'organiser funding headroom',
       sum(case when check_name in ('organiser opening cash', 'organiser contract receipts 2026',
                                    'net ticket receipts, final') then number_value
                when check_name in ('organiser operating cost recognised',
                                    'organiser distributions paid') then -number_value
                else 0 end)
       - (select amount from funding_assumption where assumption_code = 'liquidity_reserve')
from ctl_actual;

insert into ctl_actual (check_name, text_value)
select 'group ' || group_code || ' table',
       string_agg(place || ':' || club_id || ' W' || won || ' D' || drawn || ' L' || lost
                  || ' F' || gf || ' A' || ga || ' P' || points
                  || case when by_lot then ' lot' else '' end, '; ' order by place)
from ctl_group
group by group_code
union all
select 'qualifiers', string_agg(club_id::text, ', ' order by club_id) from ctl_group where place <= 2
union all
select 'tie ' || tie_id,
       side_1 || ' ' || goals_1 || '-' || goals_2 || ' ' || side_2
       || case when shootout_1 is null then ''
               else ' (shootout ' || shootout_1 || '-' || shootout_2 || ')' end
       || ', winner ' || winner
from ctl_tie
union all
select 'champion', winner::text from ctl_tie where stage_code = 'FINAL'
union all
select 'runner-up', (case when winner = side_1 then side_2 else side_1 end)::text
from ctl_tie where stage_code = 'FINAL';

-- ---------------------------------------------------------------------
-- 5. Compare
-- ---------------------------------------------------------------------

create temporary table ctl_result on commit drop as
select coalesce(e.check_name, a.check_name) as check_name,
       case when e.check_name is not null and a.check_name is not null
             and e.number_value is not distinct from a.number_value
             and e.text_value is not distinct from a.text_value
            then 'pass' else 'fail' end as status,
       'expected ' || coalesce(e.number_value::text, e.text_value, 'nothing')
       || ', found ' || coalesce(a.number_value::text, a.text_value, 'nothing') as detail
from ctl_expected e
full join ctl_actual a on a.check_name = e.check_name;

select check_name, status, detail
from ctl_result
order by case status when 'fail' then 0 else 1 end, check_name;

do $$
declare
    l_failed integer;
    l_total  integer;
    l_first  text;
begin
    select count(*) filter (where status = 'fail'), count(*),
           min(check_name || ': ' || detail) filter (where status = 'fail')
      into l_failed, l_total, l_first
      from ctl_result;
    if l_failed > 0 then
        raise exception 'control totals: % of % checks failed. First: %', l_failed, l_total, l_first;
    end if;
    raise notice 'control totals: % checks run, none failed', l_total;
end;
$$;

commit;
"""


def control_file(expected: dict[str, object]) -> str:
    """Expected values from Python, then the queries that find the same values in the tables."""
    queries = []
    for name in expected:
        kind, _, target = name.partition(" ")
        if kind == "rows":
            queries.append(f"select {literal(name)}, count(*) from {target}")
        elif kind == "sum":
            table, _, column = target.rpartition(".")
            queries.append(f"select {literal(name)}, coalesce(sum({column}), 0) from {table}")
    table_queries = "insert into ctl_actual (check_name, number_value)\n" + "\nunion all\n".join(queries) + ";"
    lines = header("Check: control totals", [
        "Every expected figure below was worked out in Python, without a database.",
        "This script works each one out again from the base tables and compares.",
        "Run it on a fresh install, after files 01 to 09. Once a settlement has been",
        "posted, the settlement tables are no longer empty and those checks fail.", "",
        "It leaves no trace: the working tables are temporary. It returns one row per",
        "check (check_name, status, detail) and stops with an error if any check fails."])
    columns = "(check_name text primary key, number_value numeric, text_value text) on commit drop;"
    lines += ["begin;", "", "set local search_path = vl;", "", "-- 1. Somewhere to put both sides", "",
              f"create temporary table ctl_expected {columns}", f"create temporary table ctl_actual {columns}", "",
              "-- 2. Expected, from Python", "", "insert into ctl_expected (check_name, number_value) values",
              value_rows((k, v) for k, v in expected.items() if not isinstance(v, str)), "",
              "insert into ctl_expected (check_name, text_value) values",
              value_rows((k, v) for k, v in expected.items() if isinstance(v, str))]
    return "\n".join(lines) + "\n" + CONTROL_QUERIES.replace("{table_queries}", table_queries)


def generate() -> dict:
    """Builds everything in memory: the text of each file, and the data behind it."""
    season = make_season()
    sell_tickets(season["fixtures"])
    names = NameMaker()
    players, player_contracts = make_players(names)
    staff, staff_contracts = make_staff(names)
    officials = make_officials(season["fixtures"], names)
    fin = build_finance(season, player_contracts, staff_contracts)
    check_finance(fin, player_contracts, season["fixtures"])

    file_05 = seed_tables(players, player_contracts, staff, staff_contracts, fin)
    file_06 = fixture_tables(season, officials, fin)
    file_09 = staging_tables(season, fin)
    expected = control_totals(season, fin, file_05 + file_06 + file_09)
    file_09.append(Table("vl.control_total", "control_name expected_value", stored_totals(expected),
                         "Worked out in Python. checks/run_all_checks.sql compares them with the tables."))
    files = {
        "05_seed_data.sql": sql_file("File 05: reference data, people, contracts, budget and prize rules", [
            "Run after 04_indexes.sql. One transaction: it loads completely or not at all.",
            "Countries and cities are real. Clubs, stadiums, people, companies and amounts",
            "are invented. Payroll and transfers are posted later, by file 08."], file_05, "vl"),
        "06_competition_fixtures.sql": sql_file("File 06: draw, fixtures, results, tickets and match costs", [
            "Run after 05_seed_data.sql. One transaction: it loads completely or not at all.",
            "Standings are not stored. PostgreSQL works them out from these results."], file_06, "vl"),
        "09_staging_and_practice.sql": sql_file("File 09: faulty import rows, practice payments and control totals", [
            "Run after 08_derived_postings.sql. The faults are deliberate and stay in",
            "vl_staging and vl_practice. Nothing here reaches the vl reports."], file_09),
        "checks/control_totals.sql": control_file(expected),
    }
    return dict(files=files, season=season, players=players, player_contracts=player_contracts, staff=staff,
                staff_contracts=staff_contracts, officials=officials, fin=fin, expected=expected,
                tables=file_05 + file_06 + file_09)


def main() -> None:
    parser = argparse.ArgumentParser(description="Write the Victors League seed files.")
    parser.add_argument("--output", type=Path, default=Path(__file__).resolve().parent.parent / "database",
                        help="folder to write to (default: the repository's database folder)")
    output = parser.parse_args().output
    result = generate()
    (output / "checks").mkdir(parents=True, exist_ok=True)
    for name, text in result["files"].items():
        data = text.encode("utf-8")  # no byte-order mark, and LF line endings on every system
        (output / name).write_bytes(data)
        print(f"{name}: {len(data):,} bytes")
    final = result["season"]["ties"][-1]
    print(f"group draws {result['season']['draws']}, champion {final['winner']}, runner-up {final['loser']}")


if __name__ == "__main__":
    main()
