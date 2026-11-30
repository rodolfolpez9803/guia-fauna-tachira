// Evaluación educativa de cuatro preguntas.
document.addEventListener('DOMContentLoaded', () => {
    document.getElementById('quizForm').addEventListener('submit', e => {
      e.preventDefault();
      const answers = {q1:'a',q2:'b',q3:'b',q4:'a'};
      let score = 0;
      for (const [question,correct] of Object.entries(answers)) {
        const chosen = document.querySelector(`input[name="${question}"]:checked`);
        if (chosen && chosen.value === correct) score++;
      }
      const result = document.getElementById('quizResult');
      result.style.display = 'block';
      result.textContent = `Obtuviste ${score} de 4 respuestas correctas. ${score === 4 ? '¡Excelente! Ya manejas los mensajes fundamentales: conocer, respetar y convivir.' : 'Repasa las fichas y vuelve a intentarlo. Lo importante es aprender a respetar la fauna y actuar con seguridad.'}`;
    });

});
