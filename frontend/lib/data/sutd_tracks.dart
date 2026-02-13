// =============================================================================
// lib/data/sutd_tracks.dart — Embedded track knowledge-base
// =============================================================================
// Auto-generated from sutd_tracks.json — do NOT edit by hand.
// Re-generate with: copy the JSON into the constant below.

const Map<String, dynamic> sutdTracksData = {
  "master_module_names": {
    "50.001": "Information Systems & Programming",
    "50.002": "Computation Structures",
    "50.003": "Elements of Software Construction",
    "50.004": "Algorithms",
    "50.005": "Computer System Engineering",
    "50.006": "User Interface Design and Implementation",
    "50.007": "Machine Learning",
    "50.012": "Networks",
    "50.017": "Graphics and Visualization",
    "50.020": "Network Security",
    "50.021": "Artificial Intelligence",
    "50.033": "Foundations of Game Design and Development",
    "50.035": "Computer Vision",
    "50.037": "Blockchain Technology",
    "50.038": "Computational Data Science",
    "50.039": "Theory and Practice of Deep Learning",
    "50.040": "Natural Language Processing",
    "50.041": "Distributed Systems and Computing",
    "50.042": "Foundations of Cybersecurity",
    "50.043": "Database Systems",
    "50.044": "System Security",
    "50.045": "Computational Fabrication",
    "50.046": "Cloud Computing and IoT",
    "50.047": "Mobile Robotics",
    "50.050": "Advanced Algorithms",
    "50.051": "Programming Language Concepts",
    "50.052": "Extended Reality",
    "50.053": "Software Testing and Verification",
    "50.054": "Compiler Design and Program Analysis",
    "50.055": "Software Abstraction",
    "50.056": "Software Abstraction Functional Programming",
    "01.116": "AI for Healthcare",
    "01.117": "Brain-Inspired Computing and its Applications",
    "30.002": "Circuits & Electronics",
    "30.115": "Digital Signal Processing",
    "30.119": "Intelligent Robotics",
    "30.202":
        "Design of Intelligent Digital Integrated Circuits and Systems",
    "40.016": "The Analytics Edge",
    "40.242": "Derivative Pricing and Risk Management",
    "40.316": "Game Theory",
    "40.319": "Statistical and Machine Learning",
    "40.324": "Fundamentals of Investing",
    "60.004": "Service Design Studio",
    "CSD_ELECTIVE": "General CSD Mapping Elective",
  },
  "track_completion_rule": {
    "required_cores": 2,
    "required_electives": 4,
    "description": "2 out of 3 track core subjects + 4 track electives",
  },
  "tracks": {
    "Artificial Intelligence": {
      "track_cores": [
        ["50.007", "40.319"],
        ["50.039"],
        ["50.021"],
      ],
      "track_electives": [
        "01.116",
        "01.117",
        "30.119",
        "40.316",
        "60.004",
      ],
      "recommended_electives": ["50.038", "50.035", "50.006", "50.040"],
      "notes":
          "Any ISTD elective (50.xxx) also counts as a track elective. 50.007/40.319 is an OR choice.",
    },
    "Data Analytics": {
      "track_cores": [
        ["50.007", "40.319"],
        ["50.038"],
        ["50.043"],
      ],
      "track_electives": ["01.116", "01.117", "40.016", "60.004"],
      "recommended_electives": ["50.035", "50.039", "50.040"],
      "notes":
          "Any ISTD elective (50.xxx) also counts as a track elective.",
    },
    "Financial Technology": {
      "track_cores": [
        ["50.007", "40.319"],
        ["50.043"],
        ["40.324"],
      ],
      "track_electives": [
        "01.116",
        "01.117",
        "40.242",
        "40.316",
        "60.004",
      ],
      "recommended_electives": ["50.038", "50.006", "50.037", "50.040"],
      "notes":
          "Any ISTD elective (50.xxx) also counts as a track elective.",
    },
    "IoT and Intelligent Systems": {
      "track_cores": [
        ["50.046", "50.012"],
        ["50.041"],
        ["50.021"],
      ],
      "track_electives": [
        "01.116",
        "01.117",
        "30.002",
        "30.115",
        "30.202",
        "60.004",
      ],
      "recommended_electives": ["50.038", "50.044"],
      "notes":
          "Any ISTD elective (50.xxx) also counts as a track elective. 50.046/50.012 is an OR choice.",
    },
    "Security": {
      "track_cores": [
        ["50.042"],
        ["50.020"],
        ["50.044"],
      ],
      "track_electives": ["01.116", "01.117", "60.004"],
      "recommended_electives": ["50.041", "50.037"],
      "notes":
          "Any ISTD elective (50.xxx) also counts as a track elective.",
    },
    "Software Engineering": {
      "track_cores": [
        ["50.043"],
        ["50.051"],
        ["50.053"],
      ],
      "track_electives": ["01.116", "01.117", "60.004"],
      "recommended_electives": ["50.041", "50.050", "50.054", "50.056"],
      "notes":
          "Any ISTD elective (50.xxx) also counts as a track elective.",
    },
    "Visual Analytics and Computing": {
      "track_cores": [
        ["50.006"],
        ["50.035", "50.039"],
        ["50.017"],
      ],
      "track_electives": ["01.116", "01.117", "60.004"],
      "recommended_electives": <String>[],
      "notes":
          "Any ISTD elective (50.xxx) also counts as a track elective. 50.035/50.039 is an OR choice.",
    },
  },
  "mandatory_cores": ["50.001", "50.002", "50.003", "50.004", "50.005"],
  "source":
      "https://www.sutd.edu.sg/istd/education/undergraduate/specialisation-tracks/",
  "last_verified": "2026-02-12",
};
