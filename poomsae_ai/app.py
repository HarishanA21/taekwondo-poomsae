import argparse
import logging

from poomsae_ai.config import AppConfig
from poomsae_ai.firebase_aggregator import FirebaseAggregationService


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Poomsae cloud aggregator")
    parser.add_argument(
        "--config",
        help="Path to the aggregator JSON config. If omitted, environment variables are used.",
    )
    parser.add_argument(
        "--once",
        action="store_true",
        help="Process one polling cycle and exit",
    )
    return parser


def main() -> None:
    parser = build_parser()
    args = parser.parse_args()

    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(name)s: %(message)s",
    )

    config = AppConfig.load(args.config)
    service = FirebaseAggregationService(config)
    if args.once:
        service.process_once()
    else:
        service.run()


if __name__ == "__main__":
    main()
