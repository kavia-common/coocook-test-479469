const formElement = document.getElementById("duplicate-form");
const recipeNameTitleElement = document.getElementById("recipe-name-title");
const recipeNameBodyElement = document.getElementById("recipe-name-body");

const setDuplicateFormValues = (e) => {
    const url = e.currentTarget.dataset.url;
    const name = e.currentTarget.dataset.name;

    formElement.setAttribute("action", url);
    recipeNameTitleElement.textContent = name;
    recipeNameBodyElement.textContent = name;
};

document
    .querySelectorAll(".duplicate-trigger")
    .forEach((elem) => elem.addEventListener("click", setDuplicateFormValues));

document
    .getElementById("duplicate-recipe-modal")
    .addEventListener("shown.bs.modal", () =>
        document.getElementById("new-name").focus()
    );
document
    .getElementById("create-recipe-modal")
    .addEventListener("shown.bs.modal", () =>
        document.getElementById("create-name").focus()
    );
