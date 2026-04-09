import argparse
import logging

from jetson_edge.config import AppConfig
from jetson_edge.service import EdgeService


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Jetson Nano edge service for poomsae scoring")
    parser.add_argument(
        "--config",
        required=True,
        help="Path to a JSON config file",
    )
    return parser


def main() -> None:
    parser = build_parser()
    args = parser.parse_args()

    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(name)s: %(message)s",
    )

    config = AppConfig.from_file(args.config)
    service = EdgeService(config)
    service.run()


if __name__ == "__main__":
    main()
