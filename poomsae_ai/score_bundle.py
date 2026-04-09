import argparse
import json

from poomsae_ai.scorer import PoomsaeCloudScorer


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Score one poomsae step bundle")
    parser.add_argument("--step", required=True, help="Step id such as step1 or step14")
    parser.add_argument("--poomsae", default="poomsae_01", help="Poomsae id")
    parser.add_argument("--front", help="Path or URL for the front-view image")
    parser.add_argument("--back", help="Path or URL for the back-view image")
    parser.add_argument("--left", help="Path or URL for the left-view image")
    parser.add_argument("--right", help="Path or URL for the right-view image")
    return parser


def main() -> None:
    args = build_parser().parse_args()
    image_refs = {
        view: ref
        for view, ref in {
            "front": args.front,
            "back": args.back,
            "left": args.left,
            "right": args.right,
        }.items()
        if ref
    }
    scorer = PoomsaeCloudScorer()
    result = scorer.evaluate_step(
        step_id=args.step,
        image_refs_by_view=image_refs,
        poomsae_id=args.poomsae,
    )
    print(json.dumps(result.to_dict(), indent=2))


if __name__ == "__main__":
    main()
