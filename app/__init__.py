"""Flask app factory."""
import os, logging
from flask import Flask


def create_app():
    app = Flask(__name__,
                template_folder=os.path.join(os.path.dirname(__file__),
                                             "..", "templates"),
                static_folder=os.path.join(os.path.dirname(__file__),
                                           "..", "static"))
    app.config["SECRET_KEY"] = os.environ.get("FLASK_SECRET", "dev-secret")
    logging.basicConfig(level=logging.INFO,
                        format="%(asctime)s %(levelname)s %(name)s: %(message)s")

    from .routes import bp
    app.register_blueprint(bp)
    return app
